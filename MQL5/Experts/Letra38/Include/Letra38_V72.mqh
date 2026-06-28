//+------------------------------------------------------------------+
//| Letra38_V72.mqh - V72 Decision Architecture + Trade Execution    |
//|                                                                   |
//| Implements: Rotation Intelligence (RIE), Multi-TF Consensus (MCE)|
//| Target/Invalidation Engine, Trade Qualification (TQE),           |
//| Decision Output Engine (DOE), Opportunity Progress,              |
//| Destination Engine, and actual MT5 order management.             |
//+------------------------------------------------------------------+
#ifndef LETRA38_V72_MQH
#define LETRA38_V72_MQH

#include "Letra38_Defines.mqh"
#include "Letra38_Inputs.mqh"
#include <Trade/Trade.mqh>

//+------------------------------------------------------------------+
//| CV72DecisionEngine - Full V72 decision architecture              |
//+------------------------------------------------------------------+
class CV72DecisionEngine
{
public:
   SDecisionOutput   decision;
   SExecProbability  execProb;
   
   CV72DecisionEngine() { decision.Reset(); execProb.Reset(); }
   
   //--- Main V72 update
   void Update(// Fixed-TF engine states
               ENUM_WAVE_DIRECTION m5Dir, ENUM_LIFECYCLE_PHASE ie1aPhase,
               double ie1aPhaseConf, double fractalCtxScore,
               // ERF state
               SERFState &erf,
               // Physics
               SObservationScores &obs, SPhysicsState &phys,
               double convexityMaturity,
               // Wave context
               SWaveContext &wave, SFractalStack &fractalStack,
               // Liquidity
               double liqHeat, bool liqSweepBull, bool liqSweepBear, bool liqVacuum,
               // HTF directions
               int m15Dir, int h1Dir, int h4Dir, int tf3Dir, int tf4Dir,
               // Scoring
               double modelConfidence, double phaseConfidence,
               // FRZ state
               int frzActiveCount, int frzBestScore, double frzBestZoneMid,
               int frzBestZoneDir, string frzBestTier, string frzBestStatus,
               bool frzInProximity, bool frzAttractorConvergence,
               // Other
               double currentClose, double atr, int currentBar,
               bool bullBOS, bool bearBOS,
               // Liquidation wave
               bool liqgActive, bool liqgObjArrival, bool liqgTrueCHoCH)
   {
      int waveDir = (int)m5Dir;
      int direction = (int)wave.direction;
      
      // ═══ V72.2 ROTATION INTELLIGENCE ENGINE (RIE) ═══
      decision.rotPressure = Clamp(
         obs.obsDecay * InpRIEW_Decay +
         obs.obsAbsorption * InpRIEW_Absorb +
         (obs.convexityScore > 40 ? obs.convexityScore * InpRIEW_Convex : 0) +
         (obs.obsLiquidity > 50 ? 15.0 : 0.0), 0, 100);
      
      decision.rotControlStability = Clamp(
         obs.obsExpansion * InpRIEW_StabExp +
         (phys.efficiency > InpEffThresh ? 30.0 :
          phys.efficiency > InpEffThresh * 0.7 ? 15.0 : 0.0) +
         (erf.edeState <= EDE_RELEASE_INITIAL ? 30.0 :
          erf.edeState <= EDE_RELEASE_SECONDARY ? 15.0 : 0.0), 0, 100);
      
      decision.rotTransferProb = Clamp(
         decision.rotPressure * InpRIEW_Press +
         (100.0 - decision.rotControlStability) * InpRIEW_StabInv +
         (erf.resolutionState == RES_UNRESOLVED ? 20.0 :
          erf.resolutionState == RES_PARTIALLY_RESOLVED ? 10.0 : 0.0), 0, 100);
      
      if(decision.rotTransferProb >= 75) decision.rotState = ROT_TRANSFER_IMMINENT;
      else if(decision.rotTransferProb >= 50) decision.rotState = ROT_CONTESTED;
      else if(decision.rotTransferProb >= 25) decision.rotState = ROT_SOFTENING;
      else decision.rotState = ROT_STABLE;
      
      // ═══ V72.3 MULTI-TF CONSENSUS ENGINE (MCE) ═══
      int agreeAll = (m15Dir == waveDir && waveDir != 0 ? 1 : 0) +
                     (h1Dir == waveDir && waveDir != 0 ? 1 : 0) +
                     (tf3Dir == waveDir && waveDir != 0 ? 1 : 0) +
                     (tf4Dir == waveDir && waveDir != 0 ? 1 : 0);
      int agreeHTF = (tf3Dir == waveDir && waveDir != 0 ? 1 : 0) +
                     (tf4Dir == waveDir && waveDir != 0 ? 1 : 0);
      int agreeExec = (m15Dir == waveDir && waveDir != 0 ? 1 : 0) +
                      (h1Dir == waveDir && waveDir != 0 ? 1 : 0);
      
      decision.mceAlignment = (waveDir == 0) ? 0.0 : agreeAll / 4.0 * 100.0;
      decision.mceHtfAlignment = (waveDir == 0) ? 0.0 :
         Clamp((agreeHTF / 2.0 * 100.0) * 0.55 + fractalCtxScore * 0.45, 0, 100);
      decision.mceExecAlignment = (waveDir == 0) ? 0.0 : agreeExec / 2.0 * 100.0;
      
      // ═══ V72.4 NARRATIVE ENGINE ═══
      bool phaseExpBull = (ie1aPhase == PHASE_EXPANSION || ie1aPhase == PHASE_NEW_HIGH);
      bool phaseExpBear = (ie1aPhase == PHASE_EXPANSION || ie1aPhase == PHASE_NEW_LOW);
      bool phasePullback = (ie1aPhase == PHASE_RETRACEMENT ||
                            ie1aPhase == PHASE_RETRACEMENT_PRECONV ||
                            ie1aPhase == PHASE_RETRACEMENT_INDUCTION ||
                            ie1aPhase == PHASE_RETRACEMENT_LIQUIDITY);
      bool phaseDR = (ie1aPhase == PHASE_DEMAND_RETURN);
      bool phaseSR = (ie1aPhase == PHASE_SUPPLY_RETURN);
      
      if(waveDir == 0)
         decision.narrative = "No Clear Narrative";
      else if(waveDir == 1 && phaseExpBull && decision.rotTransferProb < 40)
         decision.narrative = "Bullish Continuation";
      else if(waveDir == -1 && phaseExpBear && decision.rotTransferProb < 40)
         decision.narrative = "Bearish Continuation";
      else if(waveDir == 1 && (phasePullback || phaseDR))
         decision.narrative = "Bullish Pullback";
      else if(waveDir == -1 && (phasePullback || phaseSR))
         decision.narrative = "Bearish Pullback";
      else if(waveDir == 1 && (decision.rotTransferProb >= 55 || ie1aPhase == PHASE_ABSORPTION))
         decision.narrative = "Bullish Reversal Developing";
      else if(waveDir == -1 && (decision.rotTransferProb >= 55 || ie1aPhase == PHASE_ABSORPTION))
         decision.narrative = "Bearish Reversal Developing";
      else
         decision.narrative = (waveDir == 1) ? "Bullish Developing" : "Bearish Developing";
      
      decision.narrativeStrength = Clamp(
         decision.mceAlignment * 0.40 + decision.rotControlStability * 0.30 +
         (erf.resolutionState == RES_RESOLVED ? 30.0 :
          erf.resolutionState == RES_PARTIALLY_RESOLVED ? 15.0 : 0.0), 0, 100);
      
      // ═══ V72.5 INVALIDATION ENGINE ═══
      decision.bullOriginStop = (wave.point4OriginLow > 0) ?
         wave.point4OriginLow - atr * InpInvOriginBuffer : 0;
      decision.bearOriginStop = (wave.point4OriginHigh > 0) ?
         wave.point4OriginHigh + atr * InpInvOriginBuffer : 0;
      
      double demandFail = (direction == 1 && wave.flipBot > 0) ?
         wave.flipBot - atr * InpInvZoneBuffer : 0;
      double supplyFail = (direction == -1 && wave.flipTop > 0) ?
         wave.flipTop + atr * InpInvZoneBuffer : 0;
      
      decision.activeStop = (direction == 1) ?
         (demandFail > 0 ? demandFail : decision.bullOriginStop) :
         (direction == -1) ?
         (supplyFail > 0 ? supplyFail : decision.bearOriginStop) : 0;
      
      decision.invalidated = (decision.activeStop > 0) &&
         ((direction == 1 && currentClose < decision.activeStop) ||
          (direction == -1 && currentClose > decision.activeStop));
      
      decision.riskInPts = (decision.activeStop > 0) ?
         MathAbs(currentClose - decision.activeStop) : 0;
      
      // ═══ V72.6 TARGET ENGINE ═══
      // TP1 from FRZ
      decision.tp1 = 0;
      if(frzActiveCount > 0 && frzBestZoneMid > 0 && direction != 0)
      {
         bool beyond = (direction == 1) ? frzBestZoneMid > currentClose :
                                          frzBestZoneMid < currentClose;
         if(beyond && frzBestZoneDir == direction)
            decision.tp1 = frzBestZoneMid;
      }
      
      // TP2 from EAE primary attractor
      decision.tp2 = 0;
      if(erf.primaryAttractorPrice > 0)
      {
         bool beyond2 = (direction == 1) ? erf.primaryAttractorPrice > currentClose :
                        (direction == -1) ? erf.primaryAttractorPrice < currentClose : false;
         if(beyond2) decision.tp2 = erf.primaryAttractorPrice;
      }
      
      // TP3 tertiary extension
      decision.tp3 = 0;
      if(InpTETertiaryOn && direction != 0)
      {
         double base = MathMax(erf.primaryAttractorPrice > 0 ? erf.primaryAttractorPrice : currentClose,
                               erf.secondaryAttractorPrice > 0 ? erf.secondaryAttractorPrice : currentClose);
         decision.tp3 = (direction == 1) ? base + atr * InpTETertiaryATR :
                                           base - atr * InpTETertiaryATR;
      }
      
      // R:R gate
      decision.rr_tp1 = (decision.tp1 > 0 && decision.riskInPts > 0) ?
         MathAbs(decision.tp1 - currentClose) / decision.riskInPts : 0;
      decision.rrGate = (decision.rr_tp1 >= InpRRMinimum);
      
      // Expected path
      if(erf.resolutionState == RES_RESOLVED && decision.mceExecAlignment >= 70)
         decision.expectedPath = "Direct";
      else if(ie1aPhase == PHASE_DEMAND_RETURN || ie1aPhase == PHASE_SUPPLY_RETURN)
         decision.expectedPath = "Direct";
      else if(decision.rotTransferProb > 50)
         decision.expectedPath = "Retracement First";
      else if(erf.resolutionState == RES_UNRESOLVED)
         decision.expectedPath = "Range Then Breakout";
      else
         decision.expectedPath = "Direct";
      
      // ═══ V72.7 TRADE QUALIFICATION ENGINE (TQE) ═══
      double erfPure = Clamp(20.0 +
         (erf.resolutionState == RES_RESOLVED ? 30.0 :
          erf.resolutionState == RES_PARTIALLY_RESOLVED ? 20.0 : 10.0) +
         erf.primaryAttractorScore * 0.30, 0, 100);
      
      double frzEntryBonus = (frzInProximity && frzBestZoneDir == direction) ? 15.0 : 0.0;
      double tqeFrzQuality = (frzActiveCount > 0) ? Clamp(
         frzBestScore * 0.50 +
         (frzBestTier == "T1" ? 40.0 : frzBestTier == "T2" ? 25.0 :
          frzBestTier == "T3" ? 10.0 : 0.0) +
         (frzBestStatus == "Open" ? 10.0 : frzBestStatus == "Partial" ? 5.0 : 0.0) +
         frzEntryBonus, 0, 100) : 0.0;
      
      double tqeLiqQuality = Clamp(
         obs.obsLiquidity * 0.50 +
         ((liqSweepBull || liqSweepBear) ? 30.0 : 0.0) +
         (liqVacuum ? 20.0 : 0.0), 0, 100);
      
      decision.tqeScore = ie1aPhaseConf * InpTQEW_IE1A +
                           erfPure * InpTQEW_ERF +
                           tqeFrzQuality * InpTQEW_FRZ +
                           decision.mceHtfAlignment * InpTQEW_MCE +
                           erf.recursiveCompletionScore * InpTQEW_RE +
                           tqeLiqQuality * InpTQEW_LIQ;
      
      if(decision.tqeScore >= InpTQEGradeA1) decision.tqeGrade = GRADE_A_PLUS;
      else if(decision.tqeScore >= InpTQEGradeA) decision.tqeGrade = GRADE_A;
      else if(decision.tqeScore >= InpTQEGradeB) decision.tqeGrade = GRADE_B;
      else if(decision.tqeScore >= InpTQEGradeC) decision.tqeGrade = GRADE_C;
      else decision.tqeGrade = GRADE_D;
      
      decision.riskLevel = (decision.rotTransferProb > 65 || erf.resolutionState == RES_UNRESOLVED) ?
         "HIGH" : (decision.rotTransferProb > 35 || decision.tqeScore < 60) ? "MEDIUM" : "LOW";
      
      // ═══ V72.8 DECISION OUTPUT ENGINE (DOE) ═══
      // Bias
      if(waveDir == 1 && decision.mceHtfAlignment >= 75 && decision.rotControlStability >= 65)
         decision.bias = "Strong Bullish";
      else if(waveDir == 1)
         decision.bias = "Bullish";
      else if(waveDir == -1 && decision.mceHtfAlignment >= 75 && decision.rotControlStability >= 65)
         decision.bias = "Strong Bearish";
      else if(waveDir == -1)
         decision.bias = "Bearish";
      else
         decision.bias = "Neutral";
      
      // Action
      if(decision.invalidated)
         decision.action = DOE_NO_TRADE;
      else if(liqgActive && !(liqgObjArrival && liqgTrueCHoCH))
         decision.action = DOE_WAIT;
      else if(!erf.entryGate)
         decision.action = DOE_WAIT;
      else if(!decision.rrGate)
         decision.action = DOE_WAIT;
      else if(ie1aPhase == PHASE_DEMAND_RETURN && direction == 1)
         decision.action = DOE_LONG;
      else if(ie1aPhase == PHASE_SUPPLY_RETURN && direction == -1)
         decision.action = DOE_SHORT;
      else
         decision.action = DOE_WAIT;
      
      // Confidence
      decision.confidence = Clamp(
         modelConfidence * 0.50 + decision.mceAlignment * 0.25 + phaseConfidence * 0.25,
         0, (double)(frzAttractorConvergence ? InpDOECapConv : InpDOECapBase));
      
      // Entry zone
      if(frzInProximity && frzBestZoneDir == direction && frzBestZoneMid > 0)
         decision.entryMid = frzBestZoneMid;
      else if((ie1aPhase == PHASE_DEMAND_RETURN || ie1aPhase == PHASE_SUPPLY_RETURN) &&
              wave.point4OriginHigh > 0 && wave.point4OriginLow > 0)
         decision.entryMid = (wave.point4OriginHigh + wave.point4OriginLow) / 2.0;
      else
         decision.entryMid = currentClose;
      
      decision.entryHigh = decision.entryMid + atr * 0.30;
      decision.entryLow = decision.entryMid - atr * 0.30;
      decision.entryTrigger = frzInProximity ? "Limit" :
         (ie1aPhase == PHASE_DEMAND_RETURN || ie1aPhase == PHASE_SUPPLY_RETURN) ?
         "LimitOnRetest" : "Market";
      
      // ═══ V72.8b OPPORTUNITY PROGRESS ═══
      double opStruct = (waveDir == 0) ? 0.0 : (direction == waveDir ? 100.0 : 70.0);
      double opLifecycle = (ie1aPhase == PHASE_DEMAND_RETURN || ie1aPhase == PHASE_SUPPLY_RETURN) ? 100.0 :
                           (ie1aPhase == PHASE_ABSORPTION || phasePullback) ? 70.0 :
                           (ie1aPhase == PHASE_NEW_HIGH || ie1aPhase == PHASE_NEW_LOW) ? 55.0 :
                           (ie1aPhase == PHASE_EXPANSION || ie1aPhase == PHASE_EXPANSION_PRECONV ||
                            ie1aPhase == PHASE_EXPANSION_INDUCTION || ie1aPhase == PHASE_EXPANSION_LIQUIDITY) ? 45.0 : 25.0;
      double opRotation = decision.rotTransferProb;
      double opReturn = frzInProximity ? 100.0 : 0.0;
      double opHtf = decision.mceHtfAlignment;
      double opDisplace = MathMax(erf.recursiveCompletionScore, erf.dissipationProgress);
      double opConfluence = (frzAttractorConvergence ? 50.0 : 0.0) +
                            (frzInProximity && frzBestZoneDir == waveDir ? 50.0 : 0.0);
      
      double oppRaw = opStruct * 0.25 + opLifecycle * 0.15 + opRotation * 0.15 +
                      opReturn * 0.15 + opHtf * 0.10 + opDisplace * 0.10 + opConfluence * 0.10;
      
      bool oppVeto = (waveDir == 0) || decision.invalidated;
      decision.oppProgress = oppVeto ? 0.0 : oppRaw;
      
      bool inZone = frzInProximity && (frzBestZoneDir == waveDir);
      if(oppVeto)
         decision.oppState = OPP_STAND_DOWN;
      else if(decision.oppProgress >= 95 && inZone)
         decision.oppState = OPP_TRADE_ACTIVE;
      else if(decision.oppProgress >= 85)
         decision.oppState = OPP_PREPARE_EXECUTE;
      else if(decision.oppProgress >= 60)
         decision.oppState = OPP_CONFIRMING;
      else if(decision.oppProgress >= 20)
         decision.oppState = OPP_FORMING;
      else
         decision.oppState = OPP_STAND_DOWN;
      
      // ═══ EXECUTION PROBABILITY V2 ═══
      // HTF vs LTF alignment
      int htfSum = h1Dir + h4Dir;
      int htfBias = (htfSum > 0) ? 1 : (htfSum < 0) ? -1 : 0;
      bool aligned = (htfBias != 0) && (waveDir == htfBias);
      bool conflict = (htfBias != 0) && (waveDir == -htfBias);
      double consensus = fractalStack.stackScore;
      
      bool htfTrendIntact = (h1Dir == waveDir && waveDir != 0);
      bool ltfReversal = (obs.obsAbsorption > 50 || obs.obsLiquidity > 55);
      
      execProb.continuation = Clamp(
         (aligned ? 40.0 : 0.0) +
         (aligned && htfTrendIntact ? 20.0 : 0.0) +
         (htfTrendIntact && !ltfReversal ? 15.0 : 0.0) +
         consensus * 0.25 -
         (conflict ? 55.0 : 0.0) -
         (ltfReversal ? 15.0 : 0.0), 0, 100);
      
      execProb.reversal = Clamp(
         (conflict ? 35.0 : 0.0) +
         (ltfReversal ? 25.0 : 0.0) +
         (obs.obsAbsorption > 50 ? 15.0 : 0.0) +
         (convexityMaturity > 60 ? convexityMaturity * 0.15 : 0.0), 0, 100);
      
      execProb.expansion = Clamp(
         (aligned && ie1aPhase == PHASE_EXPANSION ? 35.0 : 0.0) +
         (aligned ? consensus * 0.25 : 0.0) +
         (htfTrendIntact ? 15.0 : 0.0) +
         ((liqSweepBull || liqSweepBear) ? 15.0 : 0.0), 0, 100);
      
      execProb.creation = Clamp(
         convexityMaturity * 0.45 +
         (obs.obsLiquidity > 55 ? 20.0 : 0.0) +
         ((liqSweepBull || liqSweepBear) ? 15.0 : 0.0), 0, 100);
      
      execProb.absorption = Clamp(
         obs.obsAbsorption * 0.45 +
         (conflict ? 15.0 : 0.0), 0, 100);
      
      execProb.standDown = Clamp(
         (htfBias == 0 ? 30.0 : 0.0) +
         (fractalStack.stackDir == WAVE_NEUTRAL ? 25.0 : 0.0) +
         (obs.physicsConsensus < 30 ? 20.0 : 0.0), 0, 100);
      
      // Liquidation wave gate
      if(liqgActive && !(liqgObjArrival && liqgTrueCHoCH))
      {
         execProb.reversal *= 0.4;
         execProb.absorption *= 0.4;
         execProb.standDown = Clamp(execProb.standDown + 15, 0, 100);
      }
      if(liqgObjArrival)
         execProb.reversal = Clamp(execProb.reversal + 25, 0, 100);
      
      // Directive
      double maxProb = MathMax(execProb.continuation,
                       MathMax(execProb.reversal,
                       MathMax(execProb.expansion,
                       MathMax(execProb.creation,
                       MathMax(execProb.absorption, execProb.standDown)))));
      
      if(liqgActive && !(liqgObjArrival && liqgTrueCHoCH))
         execProb.directive = "AWAIT OBJECTIVE";
      else if(execProb.standDown >= 55)
         execProb.directive = "STAND DOWN";
      else if(conflict && execProb.reversal >= 45)
         execProb.directive = "TRANSITION";
      else if(execProb.absorption == maxProb)
         execProb.directive = "ABSORPTION";
      else if(execProb.reversal == maxProb)
         execProb.directive = "REVERSAL";
      else if(execProb.creation == maxProb)
         execProb.directive = "CREATION";
      else if(execProb.expansion == maxProb)
         execProb.directive = "EXPANSION ENTRY";
      else if(execProb.continuation == maxProb)
         execProb.directive = "CONTINUATION";
      else
         execProb.directive = "AWAIT ALIGNMENT";
   }
};

//+------------------------------------------------------------------+
//| CTradeManager - MT5 Order Execution (multi-campaign aware)       |
//| Per learnings: MULTI-CAMPAIGN on hedging account, per-direction  |
//| risk management, never net opposite directions.                  |
//+------------------------------------------------------------------+
class CTradeManager
{
private:
   CTrade            m_trade;
   string            m_symbol;
   int               m_magic;
   
   // Position tracking
   int               m_longCount;
   int               m_shortCount;
   double            m_longVolume;
   double            m_shortVolume;
   
public:
   CTradeManager()
   {
      m_longCount = m_shortCount = 0;
      m_longVolume = m_shortVolume = 0;
   }
   
   //--- Initialize
   void Init(string symbol, int magic, int slippage)
   {
      m_symbol = symbol;
      m_magic = magic;
      m_trade.SetExpertMagicNumber(magic);
      m_trade.SetDeviationInPoints(slippage);
      m_trade.SetTypeFilling(ORDER_FILLING_IOC);
   }
   
   //--- Count existing positions (call before trading decisions)
   void ScanPositions()
   {
      m_longCount = m_shortCount = 0;
      m_longVolume = m_shortVolume = 0;
      
      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0) continue;
         if(PositionGetString(POSITION_SYMBOL) != m_symbol) continue;
         if(PositionGetInteger(POSITION_MAGIC) != m_magic) continue;
         
         double vol = PositionGetDouble(POSITION_VOLUME);
         if(PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY)
         {
            m_longCount++;
            m_longVolume += vol;
         }
         else
         {
            m_shortCount++;
            m_shortVolume += vol;
         }
      }
   }
   
   //--- Execute a long entry
   bool OpenLong(double lots, double sl, double tp, string comment)
   {
      if(!InpAllowHedging && m_shortCount > 0)
         return false; // Would create hedge on non-hedging logic
      if(m_longCount >= InpMaxOpenTrades)
         return false;
      
      double price = SymbolInfoDouble(m_symbol, SYMBOL_ASK);
      if(price == 0) return false;
      
      // Normalize SL/TP
      int digits = (int)SymbolInfoInteger(m_symbol, SYMBOL_DIGITS);
      sl = NormalizeDouble(sl, digits);
      tp = NormalizeDouble(tp, digits);
      
      return m_trade.Buy(lots, m_symbol, price, sl, tp, comment);
   }
   
   //--- Execute a short entry
   bool OpenShort(double lots, double sl, double tp, string comment)
   {
      if(!InpAllowHedging && m_longCount > 0)
         return false;
      if(m_shortCount >= InpMaxOpenTrades)
         return false;
      
      double price = SymbolInfoDouble(m_symbol, SYMBOL_BID);
      if(price == 0) return false;
      
      int digits = (int)SymbolInfoInteger(m_symbol, SYMBOL_DIGITS);
      sl = NormalizeDouble(sl, digits);
      tp = NormalizeDouble(tp, digits);
      
      return m_trade.Sell(lots, m_symbol, price, sl, tp, comment);
   }
   
   //--- Close all positions in a direction
   bool CloseDirection(int dir)
   {
      bool allClosed = true;
      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0) continue;
         if(PositionGetString(POSITION_SYMBOL) != m_symbol) continue;
         if(PositionGetInteger(POSITION_MAGIC) != m_magic) continue;
         
         int posDir = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ? 1 : -1;
         if(posDir == dir)
         {
            if(!m_trade.PositionClose(ticket))
               allClosed = false;
         }
      }
      return allClosed;
   }
   
   //--- Close all positions
   bool CloseAll()
   {
      bool ok = CloseDirection(1);
      ok = CloseDirection(-1) && ok;
      return ok;
   }
   
   //--- Calculate lot size based on risk
   double CalcLotSize(double riskPts)
   {
      if(InpUseFixedLot || riskPts <= 0)
         return InpLotSize;
      
      double balance = AccountInfoDouble(ACCOUNT_BALANCE);
      double riskAmount = balance * InpMaxRiskPct / 100.0;
      
      double tickValue = SymbolInfoDouble(m_symbol, SYMBOL_TRADE_TICK_VALUE);
      double tickSize = SymbolInfoDouble(m_symbol, SYMBOL_TRADE_TICK_SIZE);
      if(tickValue <= 0 || tickSize <= 0) return InpLotSize;
      
      double pointValue = tickValue / tickSize * SymbolInfoDouble(m_symbol, SYMBOL_POINT);
      if(pointValue <= 0) return InpLotSize;
      
      double lots = riskAmount / (riskPts / SymbolInfoDouble(m_symbol, SYMBOL_POINT) * pointValue);
      
      double minLot = SymbolInfoDouble(m_symbol, SYMBOL_VOLUME_MIN);
      double maxLot = SymbolInfoDouble(m_symbol, SYMBOL_VOLUME_MAX);
      double stepLot = SymbolInfoDouble(m_symbol, SYMBOL_VOLUME_STEP);
      
      lots = MathMax(minLot, MathMin(maxLot, lots));
      lots = MathFloor(lots / stepLot) * stepLot;
      
      return lots;
   }
   
   //--- Get position counts
   int GetLongCount() { return m_longCount; }
   int GetShortCount() { return m_shortCount; }
   bool HasPosition() { return (m_longCount > 0 || m_shortCount > 0); }
   int GetNetDirection() { return (m_longCount > 0 && m_shortCount == 0) ? 1 :
                                  (m_shortCount > 0 && m_longCount == 0) ? -1 : 0; }
   
   //--- Modify SL/TP on existing positions
   bool ModifyStops(int dir, double newSL, double newTP)
   {
      bool allOk = true;
      int digits = (int)SymbolInfoInteger(m_symbol, SYMBOL_DIGITS);
      newSL = NormalizeDouble(newSL, digits);
      newTP = NormalizeDouble(newTP, digits);
      
      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0) continue;
         if(PositionGetString(POSITION_SYMBOL) != m_symbol) continue;
         if(PositionGetInteger(POSITION_MAGIC) != m_magic) continue;
         
         int posDir = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ? 1 : -1;
         if(posDir != dir) continue;
         
         double currentSL = PositionGetDouble(POSITION_SL);
         double currentTP = PositionGetDouble(POSITION_TP);
         
         // Only modify if different
         if(MathAbs(currentSL - newSL) > SymbolInfoDouble(m_symbol, SYMBOL_POINT) ||
            MathAbs(currentTP - newTP) > SymbolInfoDouble(m_symbol, SYMBOL_POINT))
         {
            if(!m_trade.PositionModify(ticket, newSL, newTP))
               allOk = false;
         }
      }
      return allOk;
   }
   
   //--- Get total unrealized P&L for a direction
   double GetDirectionPnL(int dir)
   {
      double pnl = 0;
      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0) continue;
         if(PositionGetString(POSITION_SYMBOL) != m_symbol) continue;
         if(PositionGetInteger(POSITION_MAGIC) != m_magic) continue;
         
         int posDir = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ? 1 : -1;
         if(posDir == dir)
            pnl += PositionGetDouble(POSITION_PROFIT);
      }
      return pnl;
   }
};

#endif // LETRA38_V72_MQH
