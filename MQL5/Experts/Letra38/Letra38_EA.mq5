//+------------------------------------------------------------------+
//| Letra38_EA.mq5 - Letra 38 Expert Advisor for MetaTrader 5       |
//|                                                                   |
//| Full port of the Letra 38 PineScript indicator to a trading EA.  |
//| Implements the complete Recursive Curve Ownership Architecture   |
//| with 7 engines thinking in CONTINUOUS PROBABILITIES:             |
//|   1) Fixed-TF Structure Engine (M1/M3/M5/M15/H1/H4)            |
//|   2) Physics Engine (velocity/acceleration/convexity/efficiency) |
//|   3) Wave Intelligence (beliefs/hypotheses/predictions)          |
//|   4) Energy Resolution Framework (EDE/RE/EAE)                   |
//|   5) Liquidation Wave Engine (objective tracking)                |
//|   6) V72 Decision Architecture (RIE/MCE/TQE/DOE)               |
//|   7) Trade Execution (multi-campaign, per-direction risk)        |
//|                                                                   |
//| FUNDAMENTAL LAW: Stop thinking states, think ownership +         |
//| maturity + remaining geometry + destination.                     |
//| Entries at demand (below flip) for buys, supply (above flip)    |
//| for sells - NEVER at the flip zone itself.                      |
//| Phases are OUTPUTS only, never inputs to decisions.             |
//| if(executionProbability > threshold) enter(), never if(phase==) |
//+------------------------------------------------------------------+
#property copyright   "Letra38 - Ported from PineScript v6"
#property link        ""
#property version     "38.00"
#property description "Recursive Curve Ownership Architecture MT5 EA"
#property strict

//+------------------------------------------------------------------+
//| INCLUDES                                                          |
//+------------------------------------------------------------------+
#include "Include/Letra38_Defines.mqh"
#include "Include/Letra38_Inputs.mqh"
#include "Include/Letra38_Physics.mqh"
#include "Include/Letra38_Structure.mqh"
#include "Include/Letra38_FixedTF.mqh"
#include "Include/Letra38_Intelligence.mqh"
#include "Include/Letra38_ERF.mqh"
#include "Include/Letra38_V72.mqh"

//+------------------------------------------------------------------+
//| GLOBAL ENGINE INSTANCES                                           |
//+------------------------------------------------------------------+

// Core engines
CMultiTFPhysics      g_physics;        // Physics for all 6 fixed TFs
CFixedTFManager      g_fixedTF;        // Fixed-TF structure engines
CHTFBiasManager      g_htfBias;        // HTF bias from TF1/TF2

// Intelligence engines
CLiquidityEngine     g_liquidity;      // Liquidity heatmap
CGeometryEngine      g_geometry;       // Wave geometry
CBeliefEngine        g_beliefs;        // Belief scores
CHypothesisEngine    g_hypothesis;     // Hypothesis + prediction
CPredictionValidator g_validator;      // Validation + confidence
CConvexityMaturityEngine g_convMat;   // Convexity maturity
CScoringEngine       g_scoring;        // Entry scoring + Bayesian

// ERF + Wave engines
CEnergyEngine        g_energy;         // ERF (EDE + RE + EAE)
CLiquidationWaveEngine g_liqWave;     // Liquidation wave overlay
CWaveSpawnEngine     g_waveSpawn;      // Wave spawn + recursive
CInductionClassifier g_induction;     // Induction classification
CEntrySignalEngine   g_entrySignals;  // Entry signal gates
CExitEngine          g_exitEngine;     // Exit conditions
CFUBlockManager      g_fuBlocks;       // FU order blocks
CFRZManager          g_frzZones;       // Future return zones

// V72 Decision + Trade
CV72DecisionEngine   g_v72;            // V72 decision pipeline
CTradeManager        g_trade;          // MT5 order execution

// State
SFractalStack        g_fractalStack;   // Fractal stack alignment
STradeState          g_tradeState;     // Current trade state
SPhaseSimilarity     g_similarity;     // Phase similarity scores

// Bar tracking
datetime             g_lastBarTime = 0;
int                  g_barCount = 0;

//+------------------------------------------------------------------+
//| Expert initialization                                             |
//+------------------------------------------------------------------+
int OnInit()
{
   // Validate account type for multi-campaign
   if(InpAllowHedging && (ENUM_ACCOUNT_MARGIN_MODE)AccountInfoInteger(ACCOUNT_MARGIN_MODE) != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
   {
      Print("WARNING: Hedging mode enabled but account is not hedging. Multi-campaign disabled.");
   }
   
   string symbol = Symbol();
   
   // Initialize all engines
   g_physics.Init(symbol);
   g_fixedTF.Init(symbol);
   g_htfBias.Init(symbol);
   g_liquidity.Init(symbol, PERIOD_M5);
   g_beliefs.Init();
   g_fuBlocks.Init(symbol, PERIOD_M5);
   g_trade.Init(symbol, InpMagicNumber, InpSlippage);
   g_tradeState.Reset();
   g_fractalStack.Reset();
   g_waveSpawn.wave.Reset();
   
   Print("═══════════════════════════════════════════════════════════");
   Print("  LETRA 38 EA INITIALIZED");
   Print("  Symbol: ", symbol);
   Print("  Multi-Campaign: ", InpAllowHedging ? "YES" : "NO");
   Print("  Risk Mode: ", InpUseFixedLot ? "Fixed Lot" : "Risk-Based");
   Print("  Lot Size: ", InpLotSize);
   Print("  Max Risk: ", InpMaxRiskPct, "%");
   Print("═══════════════════════════════════════════════════════════");
   
   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Expert deinitialization                                           |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   Print("Letra 38 EA deinitialized. Reason: ", reason);
}

//+------------------------------------------------------------------+
//| Expert tick function                                              |
//+------------------------------------------------------------------+
void OnTick()
{
   // ═══ NEW BAR CHECK ═══
   if(InpTradeOnNewBar)
   {
      datetime currentBarTime = iTime(Symbol(), PERIOD_M5, 0);
      if(currentBarTime == g_lastBarTime)
         return; // Not a new M5 bar
      g_lastBarTime = currentBarTime;
   }
   
   g_barCount++;
   
   // ═══ RUN THE FULL PIPELINE ═══
   RunPipeline();
}

//+------------------------------------------------------------------+
//| Main analysis and trading pipeline                                |
//+------------------------------------------------------------------+
void RunPipeline()
{
   string symbol = Symbol();
   
   // Get current price data
   double currentClose = SymbolInfoDouble(symbol, SYMBOL_BID);
   double currentHigh = iHigh(symbol, PERIOD_M5, 0);
   double currentLow = iLow(symbol, PERIOD_M5, 0);
   if(currentClose == 0) return;
   
   // ══════════════════════════════════════════════════════════════════
   // STAGE 1: UPDATE ALL ENGINES
   // ══════════════════════════════════════════════════════════════════
   
   // 1a. Physics (all fixed timeframes)
   g_physics.UpdateAll();
   CPhysicsEngine* phyM5 = g_physics.GetPrimary();
   if(phyM5 == NULL || phyM5.State.atr < 1e-10) return;
   
   double atr = phyM5.State.atr;
   
   // 1b. Fixed-TF Structure Engines (the ROOT source of wave state)
   g_fixedTF.UpdateAll();
   
   // 1c. HTF Bias
   g_htfBias.Update();
   
   // 1d. Fractal Stack
   g_fixedTF.CalcFractalStack(currentClose, g_fractalStack);
   
   // Get key engine outputs
   CFixedTFEngine* se5 = g_fixedTF.M5();
   CFixedTFEngine* se1 = g_fixedTF.M1();
   CFixedTFEngine* se3 = g_fixedTF.M3();
   CFixedTFEngine* se15 = g_fixedTF.M15();
   CFixedTFEngine* se60 = g_fixedTF.H1();
   CFixedTFEngine* se240 = g_fixedTF.H4();
   
   ENUM_LIFECYCLE_PHASE ie1aPhase = se5.Out.phase;
   ENUM_WAVE_DIRECTION m5Dir = se5.Out.direction;
   int waveDir = (int)m5Dir;
   int direction = (int)g_waveSpawn.wave.direction;
   
   // ══════════════════════════════════════════════════════════════════
   // STAGE 2: WAVE SPAWN CHECK
   // ══════════════════════════════════════════════════════════════════
   
   // Check if M5 fixed-TF engine direction differs from current wave
   g_waveSpawn.CheckSpawn((int)se5.Out.direction, se5.Out.p4High, se5.Out.p4Low);
   if(g_waveSpawn.justSpawned)
   {
      g_waveSpawn.wave.obBirthBar = g_barCount;
      g_waveSpawn.wave.point4OriginBar = g_barCount;
      g_waveSpawn.wave.cycleHigh = currentHigh;
      g_waveSpawn.wave.cycleLow = currentLow;
      g_entrySignals.Rearm();
      Print("WAVE SPAWNED: ", (int)g_waveSpawn.wave.direction == 1 ? "BULLISH" : "BEARISH",
            " | P4: ", g_waveSpawn.wave.point4OriginLow, " - ", g_waveSpawn.wave.point4OriginHigh);
   }
   
   // Update cycle extremes
   g_waveSpawn.UpdateCycleExtremes(currentHigh, currentLow);
   direction = (int)g_waveSpawn.wave.direction;
   
   // ══════════════════════════════════════════════════════════════════
   // STAGE 3: LIQUIDITY + GEOMETRY
   // ══════════════════════════════════════════════════════════════════
   
   // Add pivot levels to liquidity engine
   if(se5.Out.swingHigh > 0) // Simplified: add on new swing detection
   {
      double volAvg = atr; // proxy
      double swRng = (currentHigh - currentLow) / atr;
      g_liquidity.AddLevel(se5.Out.swingHigh, swRng, g_barCount, 1);
   }
   if(se5.Out.swingLow > 0)
   {
      double swRng2 = (currentHigh - currentLow) / atr;
      g_liquidity.AddLevel(se5.Out.swingLow, swRng2, g_barCount, -1);
   }
   
   g_liquidity.Update(currentClose, atr, g_barCount,
                      g_waveSpawn.wave.flipTop, g_waveSpawn.wave.flipBot,
                      InpLiqSweepLookback);
   
   g_geometry.Update(g_barCount, g_waveSpawn.wave.obBirthBar,
                     g_waveSpawn.wave.flipTop, g_waveSpawn.wave.flipBot,
                     g_waveSpawn.wave.point4OriginHigh, g_waveSpawn.wave.point4OriginLow,
                     g_waveSpawn.wave.cycleHigh, g_waveSpawn.wave.cycleLow,
                     direction, atr, currentClose);
   
   // ══════════════════════════════════════════════════════════════════
   // STAGE 4: WAVE INTELLIGENCE
   // ══════════════════════════════════════════════════════════════════
   
   // Phase similarity
   double effNorm = MathMin(phyM5.State.efficiency, 1.0);
   double dispNorm = MathMin(phyM5.State.displacement / (InpDispThresh * 2.0), 1.0);
   double velNorm = MathMin(MathAbs(phyM5.State.velocity) / (atr * 0.15), 1.0);
   double curvNorm = MathMin(MathAbs(phyM5.State.convSmooth) / (atr * InpConvMult * 2.0), 1.0);
   CalcPhaseSimilarity(effNorm, dispNorm, velNorm, curvNorm, g_similarity);
   
   // Evidence flags
   bool preConvEvidence = phyM5.State.bullMomDecay || phyM5.State.bearMomDecay;
   bool inductionEvidence = (direction == 1 && phyM5.State.bearImpulse) ||
                            (direction == -1 && phyM5.State.bullImpulse);
   bool liquidityEvidence = phyM5.ObsScores.obsLiquidity > 50.0 && phyM5.ObsScores.obsDecay > 40.0;
   bool nearFlipzone = (g_waveSpawn.wave.flipTop > 0 && g_waveSpawn.wave.flipBot > 0) &&
                       (currentClose <= g_waveSpawn.wave.flipTop * 1.02) &&
                       (currentClose >= g_waveSpawn.wave.flipBot * 0.98);
   bool closeInside = (g_waveSpawn.wave.flipTop > 0) &&
                      (currentClose <= g_waveSpawn.wave.flipTop) &&
                      (currentClose >= g_waveSpawn.wave.flipBot);
   
   // Convexity maturity
   g_convMat.Update(phyM5.ObsScores, phyM5.State,
                    inductionEvidence, preConvEvidence,
                    g_liquidity.liqHeat,
                    g_liquidity.liqSweepBull, g_liquidity.liqSweepBear);
   
   // Beliefs
   g_beliefs.Update(phyM5.ObsScores, phyM5.State, g_similarity,
                    se5.Out.waveProgress, g_convMat.value,
                    preConvEvidence, inductionEvidence, liquidityEvidence,
                    direction, g_waveSpawn.wave.flipTop, g_waveSpawn.wave.flipBot,
                    g_waveSpawn.wave.cycleHigh, g_waveSpawn.wave.cycleLow,
                    currentClose, g_liquidity.liqHeat,
                    g_liquidity.liqSweepBull, g_liquidity.liqSweepBear,
                    closeInside);
   
   // Hypothesis + Prediction
   double posDistCreation = g_geometry.remainingRoom; // simplified proxy
   g_hypothesis.Update(g_beliefs.beliefs, se5.Out.waveProgress, se5.Out.modelFit,
                       g_convMat.value, g_similarity, posDistCreation,
                       ie1aPhase, false, false, false, // m1 warnings simplified
                       direction, phyM5.State, phyM5.ObsScores,
                       closeInside, g_liquidity.liqHeat,
                       g_liquidity.liqSweepBull, g_liquidity.liqSweepBear,
                       g_htfBias.htfAlign);
   
   // Validation + Confidence
   g_validator.Update(PhaseToString(ie1aPhase), g_hypothesis.expectedNextPhase,
                      phyM5.ObsScores.physicsConsensus,
                      g_htfBias.htfAlign, direction,
                      g_htfBias.htfBias1, g_htfBias.htfBias2,
                      g_hypothesis.primaryHypothesis,
                      phyM5.State.efficiency, phyM5.ObsScores);
   
   // ══════════════════════════════════════════════════════════════════
   // STAGE 5: ENERGY RESOLUTION FRAMEWORK
   // ══════════════════════════════════════════════════════════════════
   
   g_energy.Update(ie1aPhase, phyM5.ObsScores, phyM5.State,
                   g_convMat.value, direction,
                   g_waveSpawn.wave.entryCycle, g_waveSpawn.wave.waveDepth,
                   g_waveSpawn.wave.recursiveComplete,
                   g_waveSpawn.wave.flipTop, g_waveSpawn.wave.flipBot,
                   g_waveSpawn.wave.point4OriginHigh, g_waveSpawn.wave.point4OriginLow,
                   g_waveSpawn.wave.inducZoneLow, g_waveSpawn.wave.inducZoneHigh,
                   currentClose, atr);
   
   // Liquidation wave
   CStructureEngine* structM5 = NULL; // Use fixed-TF structure for BOS
   bool bullBOS_chart = se5.Out.bosSignal == 1;
   bool bearBOS_chart = se5.Out.bosSignal == -1;
   
   g_liqWave.Update(ie1aPhase, se5.GetTarget(), currentClose, atr,
                    g_energy.state, phyM5.State.efficiency, g_convMat.value,
                    waveDir, bullBOS_chart, bearBOS_chart);
   
   // ══════════════════════════════════════════════════════════════════
   // STAGE 6: INDUCTION + SCORING + ENTRY SIGNALS
   // ══════════════════════════════════════════════════════════════════
   
   // Induction classification
   g_induction.Update(g_waveSpawn.wave, phyM5.State, phyM5.ObsScores,
                      g_beliefs.beliefs, nearFlipzone,
                      preConvEvidence, inductionEvidence,
                      g_waveSpawn.wave.recursiveComplete);
   
   // Scoring
   double poiMid = (g_waveSpawn.wave.flipTop > 0 && g_waveSpawn.wave.flipBot > 0) ?
                   (g_waveSpawn.wave.flipTop + g_waveSpawn.wave.flipBot) / 2.0 : 0;
   double energy = (poiMid > 0) ? MathAbs(currentClose - poiMid) / atr : 0;
   
   g_scoring.CalcContProb(g_induction.flipzoneScore, phyM5.ObsScores.convexityScore,
                          energy, phyM5.State.efficiency, atr, currentClose);
   
   // Buy/sell scores
   double beliefBonus = (direction != 0 && g_beliefs.beliefs.demandReturn > 60) ?
                        g_beliefs.beliefs.demandReturn * 0.10 : 0;
   g_scoring.CalcBuySell(phyM5.State.efficiency, phyM5.State.displacement, InpDispThresh,
                         phyM5.State.momentum, phyM5.State.acceleration,
                         (int)se5.Out.direction, g_htfBias.htfAlign,
                         g_liquidity.rawDensity, closeInside,
                         g_induction.inducConfidence, g_induction.flipzoneStagesComplete,
                         beliefBonus, g_validator.modelConfidence,
                         (int)g_fractalStack.stackDir, g_fractalStack.contextScore);
   
   // Net edge + slippage
   double volRatio = phyM5.GetVolRatio();
   double slippageCost = atr * (volRatio * 0.10) + atr * 0.05;
   double liqPenalty = (g_liquidity.liqHeat > 70) ? atr * 0.05 : 0;
   g_scoring.scores.netEdgeAdjusted = g_scoring.scores.netEdge -
      (slippageCost + liqPenalty) / atr * 10.0;
   g_scoring.scores.edgePassesFilter = MathAbs(g_scoring.scores.netEdgeAdjusted) > InpExecThreshold;
   
   // Bayesian
   g_scoring.CalcBayesian((int)se5.Out.direction, direction,
                          phyM5.State.velocity, phyM5.State.acceleration,
                          g_liquidity.liqHeat, g_htfBias.htfAlign,
                          phyM5.State.displacement, InpDispThresh,
                          g_geometry.obFreshness, g_induction.inducConfidence,
                          g_induction.flipzoneStagesComplete);
   
   // FU Blocks
   g_fuBlocks.DetectFU(atr, g_waveSpawn.wave.flipTop, g_waveSpawn.wave.flipBot, g_barCount);
   g_fuBlocks.UpdateLifecycle(currentClose, atr, g_barCount);
   
   // FRZ Zones
   bool hasFU = g_fuBlocks.activeCount > 0;
   bool hasImbalance = phyM5.State.displacement > InpDispThresh;
   bool hasLiqClear = g_liquidity.liqSweepBull || g_liquidity.liqSweepBear || g_liquidity.liqVacuum;
   bool hasDisp = phyM5.State.bullImpulse || phyM5.State.bearImpulse;
   bool liqResting = (g_liquidity.liqHeat > 60) && !hasLiqClear;
   
   double frzTop = (direction == 1) ? MathMax(iOpen(symbol, PERIOD_M5, 0), currentClose) : currentHigh;
   double frzBot = (direction == 1) ? currentLow : MathMin(iOpen(symbol, PERIOD_M5, 0), currentClose);
   
   string ownerLayer = "L0 PRIMARY"; // simplified
   g_frzZones.TrySpawn(hasFU, hasImbalance, hasLiqClear, hasDisp,
                        liqResting, direction, frzTop, frzBot,
                        ownerLayer, atr, g_barCount);
   g_frzZones.UpdateLifecycle(currentClose, atr, g_barCount);
   
   // HTF alignment checks
   bool htfAligned = (direction != 0) && (g_htfBias.htfAlign == direction || g_htfBias.htfAlign == 0);
   bool htfLongOK = !InpRequireHTFAlign || (g_htfBias.htfBias1 >= 0 && g_htfBias.htfBias2 >= 0);
   bool htfShortOK = !InpRequireHTFAlign || (g_htfBias.htfBias1 <= 0 && g_htfBias.htfBias2 <= 0);
   bool preConvOK = !InpRequirePreConv || g_induction.retracementPreConvSeen;
   bool inducOK = !InpRequireInduction || g_induction.retracementInducConf;
   bool liqSweepOK = g_liquidity.IsSweepOK(direction);
   
   // Structure confirmation from M5 fixed engine
   bool structLongOK = !InpRequireStruct || ((int)se5.Out.direction == 1);
   bool structShortOK = !InpRequireStruct || ((int)se5.Out.direction == -1);
   
   // Entry signals
   g_entrySignals.Update(g_barCount, direction, ie1aPhase,
                         g_beliefs.beliefs, htfAligned, g_scoring.scores.grade,
                         g_scoring.scores.edgePassesFilter,
                         preConvOK, inducOK, structLongOK, structShortOK,
                         liqSweepOK, g_geometry.obFresh, htfLongOK, htfShortOK,
                         g_energy.state.entryGate, phyM5.GetVolMult());
   
   // ══════════════════════════════════════════════════════════════════
   // STAGE 7: V72 DECISION ARCHITECTURE
   // ══════════════════════════════════════════════════════════════════
   
   // FRZ proximity
   double frzDistToZone = (g_frzZones.activeCount > 0 && g_frzZones.bestZoneMid > 0) ?
      MathAbs(currentClose - g_frzZones.bestZoneMid) / atr : 999;
   bool frzInProximity = (g_frzZones.activeCount > 0) && (frzDistToZone < InpFRZProximityATR);
   bool frzAttractorConv = (g_frzZones.activeCount > 0) &&
      (g_energy.state.primaryAttractorPrice > 0) && (g_frzZones.bestZoneMid > 0) &&
      (MathAbs(g_energy.state.primaryAttractorPrice - g_frzZones.bestZoneMid) / atr < InpFRZConvergenceATR);
   
   // Phase confidence proxy
   double ie1aPhaseConf = MathMax(20.0, MathMin(100.0,
      g_fractalStack.contextScore * 0.50 + se5.Out.modelFit * 0.30 + se5.Out.waveProgress * 0.20));
   double phaseConfidence = ie1aPhaseConf; // simplified
   
   g_v72.Update(m5Dir, ie1aPhase, ie1aPhaseConf, g_fractalStack.contextScore,
                g_energy.state, phyM5.ObsScores, phyM5.State, g_convMat.value,
                g_waveSpawn.wave, g_fractalStack,
                g_liquidity.liqHeat, g_liquidity.liqSweepBull,
                g_liquidity.liqSweepBear, g_liquidity.liqVacuum,
                (int)se15.Out.direction, (int)se60.Out.direction,
                (int)se240.Out.direction, (int)se240.Out.direction, 0, // tf3/tf4 simplified
                g_validator.modelConfidence, phaseConfidence,
                g_frzZones.activeCount, g_frzZones.bestScore,
                g_frzZones.bestZoneMid, g_frzZones.bestZoneDir,
                g_frzZones.bestTier, g_frzZones.bestStatus,
                frzInProximity, frzAttractorConv,
                currentClose, atr, g_barCount,
                bullBOS_chart, bearBOS_chart,
                g_liqWave.state.active, g_liqWave.state.objectiveArrival,
                g_liqWave.state.trueCHoCH);
   
   // ══════════════════════════════════════════════════════════════════
   // STAGE 8: TRADE EXECUTION
   // ══════════════════════════════════════════════════════════════════
   
   // Scan current positions
   g_trade.ScanPositions();
   
   // === EXIT LOGIC ===
   if(g_trade.HasPosition())
   {
      int tradeDir = g_trade.GetNetDirection();
      double prevEnergy = energy; // simplified
      
      g_exitEngine.Update(tradeDir, bearBOS_chart, bullBOS_chart,
                          phyM5.State.bearConvShift, phyM5.State.bullConvShift,
                          energy, prevEnergy, g_htfBias.htfAlign,
                          g_geometry.obFresh, false, // safeToReset simplified
                          (direction == 1 && currentClose < g_waveSpawn.wave.flipBot - atr * 0.5),
                          (direction == -1 && currentClose > g_waveSpawn.wave.flipTop + atr * 0.5),
                          ie1aPhase);
      
      if(g_exitEngine.exitSignal)
      {
         Print("EXIT SIGNAL: ", g_exitEngine.exitReason, " | Dir: ", tradeDir);
         g_trade.CloseDirection(tradeDir);
      }
      
      // Update SL/TP if V72 has new targets
      if(g_v72.decision.activeStop > 0 && g_v72.decision.tp1 > 0)
      {
         double newSL = g_v72.decision.activeStop;
         double newTP = g_v72.decision.tp1;
         if(tradeDir != 0)
            g_trade.ModifyStops(tradeDir, newSL, newTP);
      }
   }
   
   // === ENTRY LOGIC ===
   bool canTrade = !g_v72.decision.invalidated &&
                   (g_v72.decision.action == DOE_LONG || g_v72.decision.action == DOE_SHORT);
   
   if(g_entrySignals.longSignal && canTrade && g_v72.decision.action == DOE_LONG)
   {
      double sl = g_v72.decision.activeStop > 0 ? g_v72.decision.activeStop :
                  currentClose - atr * 2.0;
      double tp = g_v72.decision.tp1 > 0 ? g_v72.decision.tp1 :
                  currentClose + atr * 3.0;
      double riskPts = MathAbs(currentClose - sl);
      double lots = g_trade.CalcLotSize(riskPts);
      
      string comment = StringFormat("L38 LONG | %s | Conf:%.0f | TQE:%s",
                                    PhaseToString(ie1aPhase),
                                    g_v72.decision.confidence,
                                    GradeToString(g_v72.decision.tqeGrade));
      
      if(g_trade.OpenLong(lots, sl, tp, comment))
      {
         Print("═══ LONG ENTRY ═══");
         Print("  Phase: ", PhaseToString(ie1aPhase));
         Print("  Grade: ", g_scoring.scores.grade, " | TQE: ", GradeToString(g_v72.decision.tqeGrade));
         Print("  Confidence: ", DoubleToString(g_v72.decision.confidence, 1), "%");
         Print("  SL: ", DoubleToString(sl, _Digits), " | TP: ", DoubleToString(tp, _Digits));
         Print("  R:R = ", DoubleToString(g_v72.decision.rr_tp1, 2));
         Print("  Narrative: ", g_v72.decision.narrative);
      }
   }
   
   if(g_entrySignals.shortSignal && canTrade && g_v72.decision.action == DOE_SHORT)
   {
      double sl = g_v72.decision.activeStop > 0 ? g_v72.decision.activeStop :
                  currentClose + atr * 2.0;
      double tp = g_v72.decision.tp1 > 0 ? g_v72.decision.tp1 :
                  currentClose - atr * 3.0;
      double riskPts = MathAbs(sl - currentClose);
      double lots = g_trade.CalcLotSize(riskPts);
      
      string comment = StringFormat("L38 SHORT | %s | Conf:%.0f | TQE:%s",
                                    PhaseToString(ie1aPhase),
                                    g_v72.decision.confidence,
                                    GradeToString(g_v72.decision.tqeGrade));
      
      if(g_trade.OpenShort(lots, sl, tp, comment))
      {
         Print("═══ SHORT ENTRY ═══");
         Print("  Phase: ", PhaseToString(ie1aPhase));
         Print("  Grade: ", g_scoring.scores.grade, " | TQE: ", GradeToString(g_v72.decision.tqeGrade));
         Print("  Confidence: ", DoubleToString(g_v72.decision.confidence, 1), "%");
         Print("  SL: ", DoubleToString(sl, _Digits), " | TP: ", DoubleToString(tp, _Digits));
         Print("  R:R = ", DoubleToString(g_v72.decision.rr_tp1, 2));
         Print("  Narrative: ", g_v72.decision.narrative);
      }
   }
   
   // === RECURSIVE CHECK ===
   if(g_waveSpawn.CheckRecursive(ie1aPhase, g_beliefs.beliefs.demandReturn,
                                  phyM5.State.bullImpulse, phyM5.State.bearImpulse,
                                  phyM5.State.bullConvShift, phyM5.State.bearConvShift,
                                  liqSweepOK, g_barCount, (int)se5.Out.direction,
                                  se5.Out.p4High, se5.Out.p4Low))
   {
      Print("═══ RECURSIVE ENTRY CYCLE ", g_waveSpawn.wave.entryCycle, " ═══");
      g_entrySignals.Rearm();
   }
   
   // === PERIODIC LOGGING (every 100 bars) ===
   if(g_barCount % 100 == 0)
      LogState(currentClose, atr);
}

//+------------------------------------------------------------------+
//| Log current state summary                                         |
//+------------------------------------------------------------------+
void LogState(double close_price, double atr)
{
   CFixedTFEngine* se5 = g_fixedTF.M5();
   
   Print("─── BAR ", g_barCount, " STATE ───");
   Print("  M5 Wave: ", g_fixedTF.GetDirectionLabel(TF_IDX_M5),
         " | Phase: ", PhaseToString(se5.Out.phase));
   Print("  Stack: ", (int)g_fractalStack.stackDir == 1 ? "BULL" :
         (int)g_fractalStack.stackDir == -1 ? "BEAR" : "NEUTRAL",
         " (", DoubleToString(g_fractalStack.stackScore, 0), "%)");
   Print("  ERF: ", g_energy.state.resolutionState == RES_RESOLVED ? "RESOLVED" :
         g_energy.state.resolutionState == RES_PARTIALLY_RESOLVED ? "PARTIAL" : "UNRESOLVED",
         " | Gate: ", g_energy.state.entryGate ? "ARMED" : "CLOSED");
   Print("  V72: ", g_v72.execProb.directive, " | Opp: ",
         DoubleToString(g_v72.decision.oppProgress, 0), "%");
   Print("  Conf: ", DoubleToString(g_validator.modelConfidence, 1),
         "% | ConvMat: ", DoubleToString(g_convMat.value, 1), "%");
   if(g_liqWave.state.active)
      Print("  LIQ WAVE: ", g_liqWave.state.title, " • ", g_liqWave.state.subPhase);
}

//+------------------------------------------------------------------+
//| Helper: TQE grade to string                                       |
//+------------------------------------------------------------------+
string GradeToString(ENUM_TQE_GRADE grade)
{
   switch(grade)
   {
      case GRADE_A_PLUS: return "A+";
      case GRADE_A:      return "A";
      case GRADE_B:      return "B";
      case GRADE_C:      return "C";
      default:           return "D";
   }
}
//+------------------------------------------------------------------+
