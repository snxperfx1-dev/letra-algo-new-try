//+------------------------------------------------------------------+
//| Letra38_ERF.mqh - Energy Resolution Framework + Wave Spawn +     |
//| Entry Signals + Adaptive Execution Lock                          |
//|                                                                   |
//| Implements: ERF (EDE + RE + EAE), Wave Spawn Engine (Section 13),|
//| Induction Zone Classification (Section 14), Entry Signals (21),  |
//| HTF Alignment Gate (19), Adaptive Execution Lock (20),           |
//| Liquidation Wave overlay (Engine 1A.7).                          |
//+------------------------------------------------------------------+
#ifndef LETRA38_ERF_MQH
#define LETRA38_ERF_MQH

#include "Letra38_Defines.mqh"
#include "Letra38_Inputs.mqh"

//+------------------------------------------------------------------+
//| CEnergyEngine - Energy Dissipation + Resolution + Attractor      |
//| (ERF = EDE + RE + EAE)                                           |
//+------------------------------------------------------------------+
class CEnergyEngine
{
public:
   SERFState         state;
   
   CEnergyEngine() { state.Reset(); }
   
   //--- Update ERF from current wave state
   void Update(ENUM_LIFECYCLE_PHASE ie1aPhase, SObservationScores &obs,
               SPhysicsState &phys, double convexityMaturity,
               int waveDir, int entryCycle, int waveDepth,
               bool recursiveComplete, double flipTop, double flipBot,
               double p4High, double p4Low, double inducZoneLow, double inducZoneHigh,
               double currentClose, double atr)
   {
      // ═══ EDE — Energy Dissipation Engine ═══
      
      // EDE State from IE1A canonical phase
      switch(ie1aPhase)
      {
         case PHASE_POINT4_ORIGIN:
         case PHASE_EXPANSION:          state.edeState = EDE_ACCUMULATING; break;
         case PHASE_EXPANSION_PRECONV:  state.edeState = EDE_RELEASE_INITIAL; break;
         case PHASE_EXPANSION_INDUCTION:state.edeState = EDE_RELEASE_SECONDARY; break;
         case PHASE_EXPANSION_LIQUIDITY:state.edeState = EDE_PURGE; break;
         case PHASE_NEW_HIGH:
         case PHASE_NEW_LOW:            state.edeState = EDE_DELIVERING; break;
         default:                       state.edeState = EDE_RESOLVING; break;
      }
      
      // Expansion energy
      state.expansionEnergy = Clamp(
         obs.obsExpansion * 0.50 +
         ((phys.bullImpulse || phys.bearImpulse) ? 30.0 : 0.0) +
         phys.efficiency * 20.0, 0, 100);
      
      // Dissipated energy
      state.dissipatedEnergy = Clamp(
         (state.edeState >= EDE_RELEASE_INITIAL ? obs.obsDecay * 0.40 : 0.0) +
         (state.edeState >= EDE_RELEASE_SECONDARY ? obs.obsCurvature * 0.30 : 0.0) +
         (state.edeState >= EDE_PURGE ? obs.obsLiquidity * 0.30 : 0.0), 0, 100);
      
      // Dissipation progress (0-100)
      state.dissipationProgress = Clamp(
         (state.edeState >= EDE_RELEASE_INITIAL ? 25.0 : 0.0) +
         (state.edeState >= EDE_RELEASE_SECONDARY ? 25.0 : 0.0) +
         (state.edeState >= EDE_PURGE ? 25.0 : 0.0) +
         (state.edeState >= EDE_DELIVERING ? 25.0 : 0.0), 0, 100);
      
      // Liquidation becoming directional
      state.liquidationBecomingDirectional =
         (state.edeState == EDE_PURGE) &&
         (phys.bullImpulse || phys.bearImpulse) &&
         (phys.efficiency > InpEffThresh * 0.8);
      
      // Delivery space score
      state.deliverySpaceScore = Clamp(
         MathMax(0.0, 100.0 - convexityMaturity), 0, 100);
      
      // Messy price = dissipation (not randomness)
      state.messyPriceIsDissipation =
         (state.edeState >= EDE_RELEASE_INITIAL && state.edeState <= EDE_PURGE) &&
         (obs.obsDecay > 30.0) &&
         (phys.efficiency < InpEffThresh * 0.9) &&
         !(phys.bullImpulse || phys.bearImpulse);
      
      // ═══ RE — Resolution Engine ═══
      
      // Expected/completed recursive cycles
      state.expectedCycles = MathMax(1, MathMin(waveDepth + 2, 4));
      state.completedCycles = MathMax(0, MathMin(entryCycle, state.expectedCycles));
      
      // Recursive completion score
      state.recursiveCompletionScore = (state.expectedCycles > 0) ?
         Clamp((double)state.completedCycles / state.expectedCycles * 100.0, 0, 100) : 0.0;
      
      // Residual energy
      state.residualEnergy = MathMax(0.0, state.expansionEnergy - state.dissipatedEnergy);
      
      // Resolution state
      state.objectiveReached = (state.edeState >= EDE_DELIVERING);
      bool fullDissipation = (state.dissipationProgress >= 75.0);
      bool absorbedReturned = (ie1aPhase == PHASE_DEMAND_RETURN || ie1aPhase == PHASE_SUPPLY_RETURN) &&
                              recursiveComplete;
      
      if(absorbedReturned && fullDissipation && state.recursiveCompletionScore >= 75.0)
         state.resolutionState = RES_RESOLVED;
      else if(state.objectiveReached && state.dissipationProgress >= 50.0)
         state.resolutionState = RES_PARTIALLY_RESOLVED;
      else
         state.resolutionState = RES_UNRESOLVED;
      
      // Revisit probability
      double residualScore = Clamp(state.residualEnergy, 0, 100);
      switch(state.resolutionState)
      {
         case RES_UNRESOLVED:
            state.revisitProbability = Clamp(residualScore * 0.90, 0, 95); break;
         case RES_PARTIALLY_RESOLVED:
            state.revisitProbability = Clamp(residualScore * 0.60, 0, 75); break;
         case RES_RESOLVED:
            state.revisitProbability = Clamp(residualScore * 0.20, 0, 25); break;
      }
      
      // ═══ EAE — Energy Attractor Engine ═══
      if(waveDir == 0 || atr < 1e-10)
      {
         state.primaryAttractorPrice = 0;
         state.secondaryAttractorPrice = 0;
      }
      else
      {
         // Primary attractor
         if(state.resolutionState == RES_UNRESOLVED)
            state.primaryAttractorPrice = (waveDir == 1) ?
               (flipBot > 0 ? flipBot : currentClose - atr * 2.0) :
               (flipTop > 0 ? flipTop : currentClose + atr * 2.0);
         else if(state.resolutionState == RES_PARTIALLY_RESOLVED)
            state.primaryAttractorPrice = (waveDir == 1) ?
               (p4Low > 0 ? p4Low : currentClose - atr) :
               (p4High > 0 ? p4High : currentClose + atr);
         else
            state.primaryAttractorPrice = 0;
         
         // Secondary attractor
         if(state.resolutionState == RES_UNRESOLVED && inducZoneLow > 0)
            state.secondaryAttractorPrice = (waveDir == 1) ? inducZoneLow : inducZoneHigh;
         else
            state.secondaryAttractorPrice = 0;
      }
      
      // Attractor scores
      state.primaryAttractorScore = Clamp(
         residualScore * 0.40 +
         (state.resolutionState == RES_UNRESOLVED ? 30.0 :
          state.resolutionState == RES_PARTIALLY_RESOLVED ? 20.0 : 5.0) +
         (state.primaryAttractorPrice > 0 ?
          MathMax(0.0, 30.0 - MathAbs(currentClose - state.primaryAttractorPrice) / atr * 5.0) : 0.0),
         0, 100);
      
      state.secondaryAttractorScore = Clamp(
         residualScore * 0.25 +
         (state.resolutionState == RES_PARTIALLY_RESOLVED ? 20.0 : 10.0) +
         (state.secondaryAttractorPrice > 0 ?
          MathMax(0.0, 20.0 - MathAbs(currentClose - state.secondaryAttractorPrice) / atr * 4.0) : 0.0),
         0, 100);
      
      // ═══ ERF Integration ═══
      
      // Active dissipation / suppress rotation
      state.activeDissipation = state.messyPriceIsDissipation;
      state.suppressRotation = state.activeDissipation &&
                               (state.edeState >= EDE_RELEASE_INITIAL) &&
                               (state.edeState <= EDE_PURGE);
      
      // ERF confidence
      state.confidence = Clamp(
         (state.resolutionState != RES_UNRESOLVED ? 40.0 : 20.0) +
         (state.resolutionState == RES_RESOLVED ? 30.0 :
          state.resolutionState == RES_PARTIALLY_RESOLVED ? 20.0 : 10.0) +
         state.primaryAttractorScore * 0.30, 0, 100);
      
      // Dissipation confidence
      state.dissipationConfidence = Clamp(
         (state.messyPriceIsDissipation ? 50.0 : 0.0) +
         state.dissipationProgress * 0.50, 0, 100);
      
      // Trade readiness
      state.tradeReadiness = Clamp(
         (state.resolutionState == RES_RESOLVED ? 40.0 :
          state.resolutionState == RES_PARTIALLY_RESOLVED ? 25.0 : 10.0) +
         state.recursiveCompletionScore * InpERFReadyResW +
         (100.0 - residualScore) * InpERFReadyResidW +
         state.confidence * InpERFReadyConfW, 0, 100);
      
      // Entry gate - armed when trade readiness meets threshold OR when
      // resolution is at least partial and dissipation has begun
      state.entryGate = !InpERFGateEnabled || 
                        (state.tradeReadiness >= InpERFEntryThreshold) ||
                        (state.resolutionState >= RES_PARTIALLY_RESOLVED) ||
                        (state.dissipationProgress >= 25.0 && state.confidence >= 30.0);
   }
};

//+------------------------------------------------------------------+
//| CLiquidationWaveEngine - Engine 1A.7 overlay (pre-objective)     |
//+------------------------------------------------------------------+
class CLiquidationWaveEngine
{
public:
   SLiquidationWave  state;
   
   CLiquidationWaveEngine() { state.Reset(); }
   
   //--- Update liquidation wave overlay
   void Update(ENUM_LIFECYCLE_PHASE ie1aPhase, double se5Target,
               double currentClose, double atr, SERFState &erf,
               double efficiency, double convexityMaturity,
               int displayWaveDirM5, bool bullBOS, bool bearBOS)
   {
      bool isRetr = (ie1aPhase == PHASE_RETRACEMENT_INDUCTION);
      bool arm = (ie1aPhase == PHASE_EXPANSION_INDUCTION) || isRetr;
      
      // Arm the liquidation wave
      if(arm && !state.active && se5Target > 0)
      {
         state.active = true;
         state.isRetracement = isRetr;
         state.target = se5Target;
         state.dir = (se5Target > currentClose) ? WAVE_BULLISH : WAVE_BEARISH;
         state.initDistance = MathMax(MathAbs(se5Target - currentClose), atr * 0.5);
      }
      
      // Update target if still armed
      if(state.active && se5Target > 0)
         state.target = se5Target;
      
      // Distance compression
      double remain = (state.active && state.target > 0) ?
                      MathAbs(state.target - currentClose) : 0;
      state.distancePct = (state.active && state.initDistance > 0) ?
                          Clamp(remain / state.initDistance * 100.0, 0, 100) : 0;
      
      // Capacity exhaustion checks
      bool capExhausted = erf.dissipationProgress > 60 || convexityMaturity > 60;
      bool resolved = (erf.resolutionState == RES_RESOLVED);
      bool energyLow = efficiency < InpEffThresh * 0.7;
      bool magnet = state.active && state.distancePct < 20;
      
      // Objective arrival (Structure ∧ Momentum ∧ Physics)
      bool arrStruct = state.active && state.target > 0 &&
                       ((state.dir == WAVE_BULLISH) ? currentClose >= state.target :
                                                      currentClose <= state.target);
      bool arrPhys = capExhausted && (resolved || magnet);
      state.objectiveArrival = arrStruct && energyLow && arrPhys;
      
      // True CHoCH
      bool counterBOS = (state.dir == WAVE_BULLISH) ? bearBOS : bullBOS;
      state.trueCHoCH = state.objectiveArrival && counterBOS && energyLow && resolved;
      
      // Sub-phase
      if(!state.active)
         state.subPhase = "";
      else if(state.objectiveArrival)
         state.subPhase = "Objective Arrival";
      else if(magnet && energyLow)
         state.subPhase = "Terminal Liquidation";
      else if(convexityMaturity > 40 || erf.dissipationProgress > 40)
         state.subPhase = "Induction";
      else if(state.distancePct < 70)
         state.subPhase = "Displacement";
      else if(state.distancePct < 95)
         state.subPhase = "Push";
      else
         state.subPhase = "Initialization";
      
      // Title
      if(!state.active)
         state.title = "";
      else if(state.isRetracement && displayWaveDirM5 == -1)
         state.title = "Pre-Supply Return Liquidation Wave";
      else if(state.isRetracement)
         state.title = "Pre-Demand Return Liquidation Wave";
      else if(displayWaveDirM5 == -1)
         state.title = "Pre-New Low Liquidation Wave";
      else
         state.title = "Pre-New High Liquidation Wave";
      
      // Retire when phase leaves induction/liquidity window
      bool inWindow = (ie1aPhase == PHASE_EXPANSION_INDUCTION) ||
                      (ie1aPhase == PHASE_EXPANSION_LIQUIDITY) ||
                      (ie1aPhase == PHASE_RETRACEMENT_INDUCTION) ||
                      (ie1aPhase == PHASE_RETRACEMENT_LIQUIDITY);
      
      if(state.active && (!inWindow || (state.objectiveArrival && state.trueCHoCH)))
         state.active = false;
      
      // Absorption gate
      if(state.objectiveArrival && state.trueCHoCH)
         state.absorbUnlocked = true;
      if(ie1aPhase == PHASE_POINT4_ORIGIN)
         state.absorbUnlocked = false;
   }
};

//+------------------------------------------------------------------+
//| CWaveSpawnEngine - Wave Spawn & Recursive Entry (Section 13)     |
//+------------------------------------------------------------------+
class CWaveSpawnEngine
{
public:
   SWaveContext      wave;
   bool              justSpawned;       // Wave spawned this bar
   bool              recursiveJustFired;// Recursive cycle fired this bar
   
   CWaveSpawnEngine()
   {
      wave.Reset();
      justSpawned = false;
      recursiveJustFired = false;
   }
   
   //--- Spawn a new wave from the fixed-TF M5 engine direction change
   bool CheckSpawn(int l0Dir, double l0P4High, double l0P4Low, int currentBar)
   {
      justSpawned = false;
      
      // Wave spawn governed by M5 fixed structure
      bool allowSpawn = (l0Dir != 0) && (l0Dir != (int)wave.direction);
      
      // COOLDOWN: minimum 10 bars between wave spawns to prevent rapid flipping
      int barsSinceLastSpawn = currentBar - wave.obBirthBar;
      if(allowSpawn && wave.direction != WAVE_NEUTRAL && barsSinceLastSpawn < 10)
         allowSpawn = false;
      
      if(allowSpawn)
      {
         SpawnWave(l0Dir, l0P4High, l0P4Low);
         justSpawned = true;
         return true;
      }
      return false;
   }
   
   //--- Check for recursive trigger (demand/supply return + CHoCH/impulse)
   bool CheckRecursive(ENUM_LIFECYCLE_PHASE ie1aPhase, double demandReturnBelief,
                       bool bullImpulse, bool bearImpulse,
                       bool bullConvShift, bool bearConvShift,
                       bool liqSweepOK, int currentBar, int l0Dir,
                       double l0P4High, double l0P4Low)
   {
      recursiveJustFired = false;
      
      // Must be in demand/supply return phase with belief > 40
      if(ie1aPhase != PHASE_DEMAND_RETURN && ie1aPhase != PHASE_SUPPLY_RETURN)
         return false;
      if(demandReturnBelief <= 40 || wave.direction == 0)
         return false;
      
      // Trigger conditions
      bool trigger = (bullImpulse || bearImpulse || bullConvShift || bearConvShift) && liqSweepOK;
      if(!trigger) return false;
      
      // Cooldown check
      static int lastRecursiveBar = 0;
      if((currentBar - lastRecursiveBar) <= InpResetBars)
         return false;
      
      lastRecursiveBar = currentBar;
      wave.recursiveComplete = true;
      wave.waveGeneration++;
      wave.entryCycle = MathMin(wave.entryCycle + 1, MAX_ENTRY_CYCLES);
      wave.isRecursiveWave = true;
      wave.waveDepth = wave.entryCycle;
      
      // Spawn new wave for the recursive cycle
      int nextDir = (l0Dir != 0) ? l0Dir : ((bullImpulse || bullConvShift) ? 1 : -1);
      SpawnWave(nextDir, l0P4High, l0P4Low);
      
      recursiveJustFired = true;
      return true;
   }
   
   //--- Update cycle extremes each bar
   void UpdateCycleExtremes(double high, double low)
   {
      if(wave.direction == 1 && high > wave.cycleHigh)
         wave.cycleHigh = high;
      if(wave.direction == -1 && low < wave.cycleLow)
         wave.cycleLow = low;
   }
   
   //--- Check for wave invalidation / reset
   bool CheckReset(double currentClose, double atr, int barsSinceCont,
                   bool bearImpulse, bool bullImpulse,
                   ENUM_LIFECYCLE_PHASE ie1aPhase, double demandRetBelief,
                   double expansionBelief, bool suppressRotation, int l0Dir)
   {
      if(wave.direction == 0) return false;
      
      // Hard invalidation: price breaks origin
      bool bullInvalid = (wave.direction == 1) && (currentClose < wave.flipBot - atr * 0.5);
      bool bearInvalid = (wave.direction == -1) && (currentClose > wave.flipTop + atr * 0.5);
      bool hardInvalid = bullInvalid || bearInvalid;
      
      // Soft reset: prolonged opposing move
      bool opposingMove = ((wave.direction == 1) && bearImpulse) ||
                          ((wave.direction == -1) && bullImpulse);
      bool softReset = (barsSinceCont > InpResetBars) && opposingMove &&
                       (ie1aPhase != PHASE_DEMAND_RETURN && ie1aPhase != PHASE_SUPPLY_RETURN) &&
                       (demandRetBelief < 30) && (expansionBelief < 30) &&
                       !suppressRotation;
      
      if(hardInvalid || softReset)
      {
         // Only reset if M5 engine disagrees
         if((int)wave.direction != l0Dir)
         {
            wave.Reset();
            return true;
         }
      }
      return false;
   }
   
private:
   void SpawnWave(int newDir, double p4High, double p4Low)
   {
      wave.lastSpawnDir = newDir;
      wave.direction = (ENUM_WAVE_DIRECTION)newDir;
      wave.flipTop = (p4High > 0) ? p4High : 0;
      wave.flipBot = (p4Low > 0) ? p4Low : 0;
      wave.barsInZone = 0;
      wave.obBirthBar = 0; // will be set by caller with current bar
      wave.point4OriginHigh = wave.flipTop;
      wave.point4OriginLow = wave.flipBot;
      wave.point4OriginBar = 0; // will be set by caller
      wave.flipzoneInducPrice = 0;
      wave.flipzoneInducLow = 0;
      wave.flipzoneInducHigh = 0;
      wave.inducExpOriginHigh = 0;
      wave.inducExpExtremeLow = 0;
      wave.inducExpOriginLow = 0;
      wave.inducExpExtremeHigh = 0;
      wave.inducRetrOriginHigh = 0;
      wave.inducRetrExtremeLow = 0;
      wave.inducRetrOriginLow = 0;
      wave.inducRetrExtremeHigh = 0;
      wave.inducZoneLow = 0;
      wave.inducZoneHigh = 0;
   }
};

//+------------------------------------------------------------------+
//| CInductionClassifier - Induction Zone Classification (Sec 14)    |
//+------------------------------------------------------------------+
class CInductionClassifier
{
public:
   double            inducConfidence;
   bool              retracementInducConf;
   bool              retracementPreConvSeen;
   bool              expansionPreConvSeen;
   bool              expansionInducConf;
   int               flipzoneStagesComplete;
   double            flipzoneScore;
   
   CInductionClassifier()
   {
      inducConfidence = 0;
      retracementInducConf = retracementPreConvSeen = false;
      expansionPreConvSeen = expansionInducConf = false;
      flipzoneStagesComplete = 0;
      flipzoneScore = 0;
   }
   
   //--- Update classification
   void Update(SWaveContext &wave, SPhysicsState &phys, SObservationScores &obs,
               SBeliefScores &beliefs, bool nearFlipzone, bool preConvEvidence,
               bool inductionEvidence, bool recursiveComplete)
   {
      // Pre-convexity / induction evidence
      expansionPreConvSeen = preConvEvidence && obs.obsDecay > 30;
      expansionInducConf = inductionEvidence;
      retracementPreConvSeen = nearFlipzone && (phys.bullMomDecay || phys.bearMomDecay);
      
      // Induction confidence (-0.5 to 1.0)
      inducConfidence = 0;
      // Simplified: positive if near flipzone with correct impulse context
      if(nearFlipzone && (phys.bullImpulse || phys.bearImpulse))
         inducConfidence = 0.5;
      
      // Flipzone stages complete
      if(beliefs.demandReturn > 75 && recursiveComplete)
         flipzoneStagesComplete = 5;
      else if(beliefs.demandReturn > 60)
         flipzoneStagesComplete = 4;
      else if(beliefs.retracement > 55)
         flipzoneStagesComplete = 3;
      else if(retracementInducConf)
         flipzoneStagesComplete = 2;
      else if(retracementPreConvSeen)
         flipzoneStagesComplete = 1;
      else
         flipzoneStagesComplete = 0;
      
      flipzoneScore = flipzoneStagesComplete / 5.0 * 100.0;
   }
};

//+------------------------------------------------------------------+
//| CEntrySignalEngine - Entry signal generation (Section 21)        |
//| Combines all gates: belief, structure, HTF, grade, lock, ERF     |
//+------------------------------------------------------------------+
class CEntrySignalEngine
{
private:
   // Execution lock state
   int               m_lastSignalBar;
   int               m_lastLongBar;
   int               m_lastShortBar;
   bool              m_engineArmed;
   
public:
   bool              longSignal;
   bool              shortSignal;
   
   CEntrySignalEngine()
   {
      m_lastSignalBar = m_lastLongBar = m_lastShortBar = 0;
      m_engineArmed = true;
      longSignal = shortSignal = false;
   }
   
   //--- Rearm on recursive fire or induction re-entry
   void Rearm() { m_engineArmed = true; }
   
   //--- Update entry signals
   void Update(int currentBar, int waveDir, ENUM_LIFECYCLE_PHASE ie1aPhase,
               SBeliefScores &beliefs, bool htfAligned, string grade,
               bool edgePassesFilter, bool preConvOK, bool inducOK,
               bool structLongOK, bool structShortOK,
               bool liqSweepOK, bool obFresh, bool htfLongOK, bool htfShortOK,
               bool erfEntryGate, double volMult)
   {
      longSignal = false;
      shortSignal = false;
      
      // Dynamic lock bars
      int dynamicLock = (int)MathRound(InpBaseLockBars * volMult);
      
      // Lock checks
      bool globalLocked = (m_lastSignalBar > 0) &&
                          ((currentBar - m_lastSignalBar) < dynamicLock);
      bool longLocked = (m_lastLongBar > 0) &&
                        ((currentBar - m_lastLongBar) < dynamicLock);
      bool shortLocked = (m_lastShortBar > 0) &&
                         ((currentBar - m_lastShortBar) < dynamicLock);
      bool signalLocked = globalLocked && !m_engineArmed;
      
      // Grade check
      bool gradeOK = InpUseStrictStruct ?
         (grade == "A+" || grade == "A" || grade == "B") :
         (grade == "A+" || grade == "A" || grade == "B" || grade == "C");
      
      // Belief entry gates — MULTI-PHASE EXECUTION
      // Primary: Demand/Supply Return (highest conviction)
      // Secondary: Absorption + strong HTF alignment (reversal entry)
      // Tertiary: Expansion with full stack + impulse (continuation entry)
      bool primaryLong = (waveDir == 1) &&
                         (ie1aPhase == PHASE_DEMAND_RETURN) &&
                         (beliefs.demandReturn > 30);
      
      bool primaryShort = (waveDir == -1) &&
                          (ie1aPhase == PHASE_SUPPLY_RETURN) &&
                          (beliefs.demandReturn > 30);
      
      // Secondary: enter on retracement/absorption when structure is strong
      bool secondaryLong = (waveDir == 1) &&
                           (ie1aPhase == PHASE_RETRACEMENT || ie1aPhase == PHASE_ABSORPTION ||
                            ie1aPhase == PHASE_RETRACEMENT_PRECONV || ie1aPhase == PHASE_RETRACEMENT_INDUCTION ||
                            ie1aPhase == PHASE_EXPANSION_PRECONV || ie1aPhase == PHASE_EXPANSION_INDUCTION) &&
                           (beliefs.retracement > 25 || beliefs.absorption > 25 || beliefs.convexity > 30);
      
      bool secondaryShort = (waveDir == -1) &&
                            (ie1aPhase == PHASE_RETRACEMENT || ie1aPhase == PHASE_ABSORPTION ||
                             ie1aPhase == PHASE_RETRACEMENT_PRECONV || ie1aPhase == PHASE_RETRACEMENT_INDUCTION ||
                             ie1aPhase == PHASE_EXPANSION_PRECONV || ie1aPhase == PHASE_EXPANSION_INDUCTION) &&
                            (beliefs.retracement > 25 || beliefs.absorption > 25 || beliefs.convexity > 30);
      
      // Tertiary: continuation entry during expansion with alignment
      bool tertiaryLong = (waveDir == 1) &&
                          (ie1aPhase == PHASE_EXPANSION || ie1aPhase == PHASE_NEW_HIGH ||
                           ie1aPhase == PHASE_EXPANSION_LIQUIDITY) &&
                          (beliefs.expansion > 30);
      
      bool tertiaryShort = (waveDir == -1) &&
                           (ie1aPhase == PHASE_EXPANSION || ie1aPhase == PHASE_NEW_LOW ||
                            ie1aPhase == PHASE_EXPANSION_LIQUIDITY) &&
                           (beliefs.expansion > 30);
      
      bool beliefEntryLong = primaryLong || secondaryLong || tertiaryLong;
      bool beliefEntryShort = primaryShort || secondaryShort || tertiaryShort;
      
      // === LONG SIGNAL ===
      // Core gates only: belief phase + grade + edge + ERF gate + not locked
      // HTF/structure/liq quality handled by V72 TQE scoring (not hard gates)
      longSignal = beliefEntryLong && gradeOK &&
                   !signalLocked && !longLocked &&
                   edgePassesFilter && erfEntryGate &&
                   obFresh;
      
      // === SHORT SIGNAL ===
      shortSignal = beliefEntryShort && gradeOK &&
                    !signalLocked && !shortLocked &&
                    edgePassesFilter && erfEntryGate &&
                    obFresh;
      
      // Update lock state
      if(longSignal)
      {
         m_lastSignalBar = currentBar;
         m_lastLongBar = currentBar;
         m_engineArmed = false;
      }
      if(shortSignal)
      {
         m_lastSignalBar = currentBar;
         m_lastShortBar = currentBar;
         m_engineArmed = false;
      }
   }
};

//+------------------------------------------------------------------+
//| CExitEngine - Trade exit conditions (Section 24)                 |
//+------------------------------------------------------------------+
class CExitEngine
{
public:
   bool              exitSignal;
   string            exitReason;
   
   CExitEngine() { exitSignal = false; exitReason = ""; }
   
   //--- Check exit conditions
   void Update(int tradeDir, bool bearBOS, bool bullBOS,
               bool bearConvShift, bool bullConvShift,
               double energy, double prevEnergy, int htfAlign,
               bool obFresh, bool safeToReset,
               bool bullInvalid, bool bearInvalid,
               ENUM_LIFECYCLE_PHASE ie1aPhase)
   {
      exitSignal = false;
      exitReason = "";
      
      if(tradeDir == 0) return;
      
      // BOS against trade
      if(tradeDir == 1 && bearBOS)
      { exitSignal = true; exitReason = "Bear BOS"; return; }
      if(tradeDir == -1 && bullBOS)
      { exitSignal = true; exitReason = "Bull BOS"; return; }
      
      // Convexity shift with energy decline
      if(tradeDir == 1 && bearConvShift && energy < prevEnergy)
      { exitSignal = true; exitReason = "Bear conv shift"; return; }
      if(tradeDir == -1 && bullConvShift && energy < prevEnergy)
      { exitSignal = true; exitReason = "Bull conv shift"; return; }
      
      // HTF misalignment
      if(tradeDir == 1 && htfAlign == -1)
      { exitSignal = true; exitReason = "HTF bearish"; return; }
      if(tradeDir == -1 && htfAlign == 1)
      { exitSignal = true; exitReason = "HTF bullish"; return; }
      
      // OB expired
      if(!obFresh)
      { exitSignal = true; exitReason = "OB expired"; return; }
      
      // Structure reset
      if(safeToReset)
      { exitSignal = true; exitReason = "Structure reset"; return; }
      
      // Origin invalidation
      if(tradeDir == 1 && bullInvalid)
      { exitSignal = true; exitReason = "Origin invalidated"; return; }
      if(tradeDir == -1 && bearInvalid)
      { exitSignal = true; exitReason = "Origin invalidated"; return; }
      
      // IE1A phase gate: absorption or retracement
      if(ie1aPhase == PHASE_ABSORPTION || ie1aPhase == PHASE_RETRACEMENT)
      { exitSignal = true; exitReason = "Phase: " + PhaseToString(ie1aPhase); return; }
   }
};

//+------------------------------------------------------------------+
//| CFUBlockManager - FU Order Block tracking (Section 26/DIE-2)     |
//+------------------------------------------------------------------+
class CFUBlockManager
{
private:
   SFUBlock          m_blocks[];
   int               m_count;
   string            m_symbol;
   ENUM_TIMEFRAMES   m_timeframe;
   
public:
   bool              anyBullActive;
   bool              anyBearActive;
   int               activeCount;
   
   CFUBlockManager()
   {
      m_count = 0;
      anyBullActive = anyBearActive = false;
      activeCount = 0;
   }
   
   void Init(string symbol, ENUM_TIMEFRAMES tf)
   {
      m_symbol = symbol;
      m_timeframe = tf;
      m_count = 0;
      ArrayResize(m_blocks, 0);
   }
   
   //--- Detect and add FU blocks
   void DetectFU(double atr, double flipTop, double flipBot, int currentBar)
   {
      if(atr < 1e-10) return;
      
      MqlRates rates[];
      ArraySetAsSeries(rates, true);
      if(CopyRates(m_symbol, m_timeframe, 0, 3, rates) < 3) return;
      
      double prevRange = rates[1].high - rates[1].low;
      if(prevRange < atr * 0.5) return;
      
      double prevBody = MathAbs(rates[1].close - rates[1].open);
      double prevBodyRatio = prevBody / prevRange;
      double prevUpperWick = rates[1].high - MathMax(rates[1].open, rates[1].close);
      double prevLowerWick = MathMin(rates[1].open, rates[1].close) - rates[1].low;
      
      // Bear FU: strong bearish body, upper wick, gap down leave
      bool bearFU = (prevBodyRatio >= InpFUMinBodyRatio) &&
                    (rates[1].close < rates[1].open) &&
                    (prevUpperWick / prevRange >= InpFUMinWickRatio) &&
                    (rates[0].open < rates[1].close - atr * 0.05);
      
      // Bull FU: strong bullish body, lower wick, gap up leave
      bool bullFU = (prevBodyRatio >= InpFUMinBodyRatio) &&
                    (rates[1].close > rates[1].open) &&
                    (prevLowerWick / prevRange >= InpFUMinWickRatio) &&
                    (rates[0].open > rates[1].close + atr * 0.05);
      
      if(bearFU)
         AddBlock(MathMax(rates[1].open, rates[1].close), rates[1].low, currentBar - 1, WAVE_BEARISH);
      if(bullFU)
         AddBlock(rates[1].high, MathMin(rates[1].open, rates[1].close), currentBar - 1, WAVE_BULLISH);
   }
   
   //--- Update lifecycle of all blocks
   void UpdateLifecycle(double currentClose, double atr, int currentBar)
   {
      anyBullActive = anyBearActive = false;
      activeCount = 0;
      
      for(int i = m_count - 1; i >= 0; i--)
      {
         int age = currentBar - m_blocks[i].birthBar;
         
         // Expire or invalidate
         if(age >= InpFUMaxBarsActive)
         { RemoveBlock(i); continue; }
         
         // Update state
         if(age <= 3)
            m_blocks[i].state = FU_FRESH;
         else if(currentClose <= m_blocks[i].top && currentClose >= m_blocks[i].bot)
            m_blocks[i].state = FU_INTERACTING;
         else if((m_blocks[i].dir == WAVE_BULLISH && currentClose < m_blocks[i].bot - atr * 0.5) ||
                 (m_blocks[i].dir == WAVE_BEARISH && currentClose > m_blocks[i].top + atr * 0.5))
         { m_blocks[i].state = FU_INVALIDATED; RemoveBlock(i); continue; }
         else if(age > 3)
            m_blocks[i].state = FU_ACTIVE;
         
         // Track active
         if(m_blocks[i].state == FU_ACTIVE || m_blocks[i].state == FU_FRESH ||
            m_blocks[i].state == FU_INTERACTING)
         {
            activeCount++;
            if(m_blocks[i].dir == WAVE_BULLISH) anyBullActive = true;
            if(m_blocks[i].dir == WAVE_BEARISH) anyBearActive = true;
         }
      }
   }
   
private:
   void AddBlock(double top, double bot, int bar, ENUM_WAVE_DIRECTION dir)
   {
      if(m_count >= MAX_FU_BLOCKS)
         RemoveBlock(0); // Remove oldest
      
      ArrayResize(m_blocks, m_count + 1);
      m_blocks[m_count].top = top;
      m_blocks[m_count].bot = bot;
      m_blocks[m_count].birthBar = bar;
      m_blocks[m_count].dir = dir;
      m_blocks[m_count].state = FU_FRESH;
      m_count++;
   }
   
   void RemoveBlock(int idx)
   {
      for(int i = idx; i < m_count - 1; i++)
         m_blocks[i] = m_blocks[i + 1];
      m_count--;
      ArrayResize(m_blocks, m_count);
   }
};

//+------------------------------------------------------------------+
//| CFRZManager - Future Return Zone management (Section 17-19)      |
//+------------------------------------------------------------------+
class CFRZManager
{
private:
   SFRZZone          m_zones[];
   int               m_count;
   int               m_totalSpawned;
   
public:
   int               activeCount;
   int               bullCount;
   int               bearCount;
   int               bestScore;
   double            bestZoneTop;
   double            bestZoneBot;
   double            bestZoneMid;
   int               bestZoneDir;
   string            bestTier;
   string            bestStatus;
   
   CFRZManager()
   {
      m_count = 0;
      m_totalSpawned = 0;
      activeCount = bullCount = bearCount = bestScore = 0;
      bestZoneTop = bestZoneBot = bestZoneMid = 0;
      bestZoneDir = 0;
      bestTier = "-";
      bestStatus = "-";
   }
   
   //--- Try to spawn a new FRZ zone
   void TrySpawn(bool hasFU, bool hasImbalance, bool hasLiqClear, bool hasDisp,
                 bool liqResting, int waveDir, double zoneTop, double zoneBot,
                 string ownerLayer, double atr, int currentBar)
   {
      int score = (hasFU ? 25 : 0) + (hasImbalance ? 25 : 0) +
                  (hasLiqClear ? 25 : 0) + (hasDisp ? 25 : 0);
      
      bool approved = !liqResting;
      bool spawn = approved && (score >= InpFRZMinScore) && score > 0 &&
                   (hasFU || hasImbalance) && (waveDir != 0);
      
      // Dedup check
      if(spawn)
      {
         for(int i = 0; i < m_count; i++)
         {
            double overHi = MathMin(zoneTop, m_zones[i].top);
            double overLo = MathMax(zoneBot, m_zones[i].bot);
            double overlap = MathMax(0.0, overHi - overLo);
            if(overlap / MathMax(zoneTop - zoneBot, 1e-10) > 0.5)
            { spawn = false; break; }
         }
      }
      
      if(spawn && m_count < MAX_FRZ_ZONES)
      {
         m_totalSpawned++;
         ArrayResize(m_zones, m_count + 1);
         m_zones[m_count].top = zoneTop;
         m_zones[m_count].bot = zoneBot;
         m_zones[m_count].birthBar = currentBar;
         m_zones[m_count].dir = (ENUM_WAVE_DIRECTION)waveDir;
         m_zones[m_count].score = score;
         m_zones[m_count].status = FRZ_OPEN;
         m_zones[m_count].classification = (score >= 76) ? "Exceptional" :
                                            (score >= 51) ? "Strong" :
                                            (score >= 26) ? "Moderate" : "Weak";
         m_zones[m_count].tier = (score >= 76) ? "T1" : (score >= 51) ? "T2" :
                                  (score >= 26 && hasFU) ? "T3" : "T4";
         m_zones[m_count].owner = ownerLayer;
         m_zones[m_count].idx = m_totalSpawned;
         m_count++;
      }
   }
   
   //--- Update lifecycle and compute stats
   void UpdateLifecycle(double currentClose, double atr, int currentBar)
   {
      activeCount = bullCount = bearCount = bestScore = 0;
      bestZoneTop = bestZoneBot = bestZoneMid = 0;
      bestZoneDir = 0;
      bestTier = "-";
      bestStatus = "-";
      
      for(int i = m_count - 1; i >= 0; i--)
      {
         int age = currentBar - m_zones[i].birthBar;
         
         // Remove expired/terminal
         if(age >= InpFRZMaxBarsActive || m_zones[i].status == FRZ_MITIGATED ||
            m_zones[i].status == FRZ_INVALIDATED)
         { RemoveZone(i); continue; }
         
         // Status transitions
         bool wickIn = (currentClose >= m_zones[i].bot && currentClose <= m_zones[i].top);
         bool closeIn = wickIn; // simplified
         bool invalid = ((int)m_zones[i].dir == 1 && currentClose < m_zones[i].bot - atr * 0.1) ||
                        ((int)m_zones[i].dir == -1 && currentClose > m_zones[i].top + atr * 0.1);
         
         if(closeIn)
            m_zones[i].status = FRZ_MITIGATED;
         else if(invalid)
            m_zones[i].status = FRZ_INVALIDATED;
         else if(m_zones[i].status == FRZ_OPEN && wickIn)
            m_zones[i].status = FRZ_PARTIAL;
         
         // Stats for active zones
         if(m_zones[i].status == FRZ_OPEN || m_zones[i].status == FRZ_PARTIAL)
         {
            activeCount++;
            if((int)m_zones[i].dir == 1) bullCount++;
            else bearCount++;
            
            if(m_zones[i].score > bestScore)
            {
               bestScore = m_zones[i].score;
               bestZoneTop = m_zones[i].top;
               bestZoneBot = m_zones[i].bot;
               bestZoneMid = (m_zones[i].top + m_zones[i].bot) / 2.0;
               bestZoneDir = (int)m_zones[i].dir;
               bestTier = m_zones[i].tier;
               bestStatus = (m_zones[i].status == FRZ_OPEN) ? "Open" : "Partial";
            }
         }
      }
   }
   
   //--- Get best zone in a specific direction that's beyond current price
   double GetBestTargetZone(int direction, double currentClose)
   {
      int bestSc = -1;
      double bestMid = 0;
      for(int i = 0; i < m_count; i++)
      {
         if(m_zones[i].status != FRZ_OPEN && m_zones[i].status != FRZ_PARTIAL) continue;
         if((int)m_zones[i].dir != direction) continue;
         double mid = (m_zones[i].top + m_zones[i].bot) / 2.0;
         bool beyond = (direction == 1) ? (mid > currentClose) : (mid < currentClose);
         if(beyond && m_zones[i].score > bestSc)
         {
            bestSc = m_zones[i].score;
            bestMid = mid;
         }
      }
      return bestMid;
   }
   
private:
   void RemoveZone(int idx)
   {
      for(int i = idx; i < m_count - 1; i++)
         m_zones[i] = m_zones[i + 1];
      m_count--;
      ArrayResize(m_zones, m_count);
   }
};

#endif // LETRA38_ERF_MQH
