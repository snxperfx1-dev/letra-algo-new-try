//+------------------------------------------------------------------+
//| Letra38_Intelligence.mqh - Liquidity, Geometry & Wave Intelligence|
//| Implements: Sections 10 (Liquidity Heatmap), 11 (Geometry),      |
//| 12 (Wave Intelligence: Beliefs, Phase Proximity, Hypothesis,     |
//| Prediction, Validation, Adaptive Confidence, Wave Deviation,     |
//| M1 Early Warning, MTF Belief Stack, Convexity Maturity).         |
//+------------------------------------------------------------------+
#ifndef LETRA38_INTELLIGENCE_MQH
#define LETRA38_INTELLIGENCE_MQH

#include "Letra38_Defines.mqh"
#include "Letra38_Inputs.mqh"
#include "Letra38_Physics.mqh"

//+------------------------------------------------------------------+
//| CLiquidityEngine - Liquidity Heatmap (Section 10)                |
//| Tracks pivot levels, weights, ages. Computes density/heat.       |
//+------------------------------------------------------------------+
class CLiquidityEngine
{
private:
   string            m_symbol;
   ENUM_TIMEFRAMES   m_timeframe;
   
   // Level storage
   SLiquidityLevel   m_levels[];
   int               m_count;
   
public:
   // Outputs
   double            liqHeat;          // 0-100 overall liquidity heat
   double            densityAbove;     // weighted density above price
   double            densityBelow;     // weighted density below price
   double            rawDensity;       // density at current price
   bool              liqVacuum;        // low density = open space
   bool              liqSweepBull;     // sweep above flipTop
   bool              liqSweepBear;     // sweep below flipBot
   string            liqZone;          // "Open space" / "Active" / "Congested"
   
   CLiquidityEngine()
   {
      m_count = 0;
      liqHeat = densityAbove = densityBelow = rawDensity = 0;
      liqVacuum = false;
      liqSweepBull = liqSweepBear = false;
      liqZone = "Open space";
   }
   
   void Init(string symbol, ENUM_TIMEFRAMES tf)
   {
      m_symbol = symbol;
      m_timeframe = tf;
      m_count = 0;
      ArrayResize(m_levels, 0);
   }
   
   //--- Add a new pivot level
   void AddLevel(double price, double weight, int barIdx, int type)
   {
      if(m_count >= MAX_PIVOT_HISTORY)
      {
         // Remove oldest
         for(int i = 0; i < m_count - 1; i++)
            m_levels[i] = m_levels[i + 1];
         m_count--;
      }
      
      ArrayResize(m_levels, m_count + 1);
      m_levels[m_count].price = price;
      m_levels[m_count].weight = weight;
      m_levels[m_count].bar = barIdx;
      m_levels[m_count].type = type;
      m_count++;
   }
   
   //--- Main update
   void Update(double currentClose, double currentATR, int currentBar,
               double flipTop, double flipBot, int sweepLookbackBars)
   {
      if(currentATR < 1e-10) return;
      
      double radiusP = currentATR * InpLiqRadius;
      double radiusWide = radiusP * 3.0;
      
      rawDensity = 0;
      densityAbove = 0;
      densityBelow = 0;
      
      for(int i = 0; i < m_count; i++)
      {
         double lvl = m_levels[i].price;
         double wt = m_levels[i].weight;
         int age = currentBar - m_levels[i].bar;
         double decay = MathPow(InpLiqAgDecay, MathMax(age, 0));
         double dist = MathAbs(currentClose - lvl);
         
         if(dist < radiusP)
            rawDensity += wt * decay;
         
         if(dist < radiusWide)
         {
            double contribution = wt * decay * (1.0 - dist / radiusWide);
            if(lvl > currentClose)
               densityAbove += contribution;
            else
               densityBelow += contribution;
         }
      }
      
      // Heat score (0-100)
      double heatRaw = MathMin((densityAbove + densityBelow) / 2.0, 5.0) / 5.0 * 100.0;
      liqHeat = Clamp(heatRaw, 0, 100);
      
      // Zone classification
      liqZone = (liqHeat < 30) ? "Open space" : (liqHeat < 70) ? "Active" : "Congested";
      
      // Vacuum
      liqVacuum = (rawDensity < 0.5);
      
      // Sweep detection (using highest/lowest over lookback)
      MqlRates rates[];
      ArraySetAsSeries(rates, true);
      int copied = CopyRates(m_symbol, m_timeframe, 0, sweepLookbackBars + 1, rates);
      if(copied >= sweepLookbackBars)
      {
         double swH = 0, swL = DBL_MAX;
         for(int i = 0; i < sweepLookbackBars; i++)
         {
            if(rates[i].high > swH) swH = rates[i].high;
            if(rates[i].low < swL) swL = rates[i].low;
         }
         liqSweepBull = (flipTop > 0) && (swH > flipTop);
         liqSweepBear = (flipBot > 0) && (swL < flipBot);
      }
   }
   
   //--- Check if liquidity sweep requirement is met
   bool IsSweepOK(int waveDir)
   {
      if(!InpRequireLiqSweep) return true;
      if(waveDir == 1 && (liqSweepBull || liqVacuum)) return true;
      if(waveDir == -1 && (liqSweepBear || liqVacuum)) return true;
      return false;
   }
};

//+------------------------------------------------------------------+
//| CGeometryEngine - Wave Geometry (Section 11)                     |
//| Tracks: OB age/freshness, origin-to-extreme, flipzone width,     |
//| remaining room, cycle capacity, zone precision.                  |
//+------------------------------------------------------------------+
class CGeometryEngine
{
public:
   // Outputs
   int               obAge;
   bool              obFresh;
   double            obFreshness;       // 0-1
   double            originToExtreme;
   double            extremeToFlipzone;
   double            flipzoneWidth;
   double            remainingRoom;     // 0-100
   double            availableSpace;
   string            cycleCapacity;     // "ROOM: HIGH/MID/LOW"
   bool              geoFullConvexity;
   bool              geoPartialConvexity;
   bool              geoAbsorptionOnly;
   double            zonePrecision;     // 0-100
   
   CGeometryEngine()
   {
      Reset();
   }
   
   void Reset()
   {
      obAge = 0;
      obFresh = false;
      obFreshness = 0;
      originToExtreme = extremeToFlipzone = flipzoneWidth = 0;
      remainingRoom = availableSpace = 0;
      cycleCapacity = "-";
      geoFullConvexity = geoPartialConvexity = geoAbsorptionOnly = false;
      zonePrecision = 0;
   }
   
   //--- Update geometry from wave context
   void Update(int currentBar, int obBirthBar, double flipTop, double flipBot,
               double p4High, double p4Low, double cycleHigh, double cycleLow,
               int waveDir, double atr, double currentClose)
   {
      if(atr < 1e-10) return;
      
      // OB age and freshness
      obAge = (obBirthBar > 0) ? (currentBar - obBirthBar) : 0;
      obFresh = (obAge <= InpOBMaxBars);
      obFreshness = (obBirthBar > 0) ? MathMax(0.0, 1.0 - (double)obAge / InpOBMaxBars) : 0.0;
      
      // Origin to extreme
      if(p4High > 0 && p4Low > 0)
      {
         double orig = (waveDir == 1) ? p4Low : p4High;
         double extr = (waveDir == 1) ? (cycleHigh > 0 ? cycleHigh : orig) :
                                         (cycleLow > 0 ? cycleLow : orig);
         originToExtreme = MathAbs(extr - orig);
      }
      
      // Extreme to flipzone
      if(flipTop > 0 && flipBot > 0 && (cycleHigh > 0 || cycleLow > 0))
      {
         double fzMid = (flipTop + flipBot) / 2.0;
         double extr = (waveDir == 1) ? cycleHigh : cycleLow;
         if(extr > 0)
            extremeToFlipzone = MathAbs(extr - fzMid);
      }
      
      // Flipzone width
      if(flipTop > 0 && flipBot > 0)
         flipzoneWidth = flipTop - flipBot;
      
      // Remaining room (distance to flipzone mid as % of 4*ATR)
      if(flipTop > 0 && flipBot > 0)
      {
         double fzMid = (flipTop + flipBot) / 2.0;
         remainingRoom = Clamp(MathAbs(currentClose - fzMid) / (atr * 4.0) * 100.0, 0, 100);
      }
      availableSpace = remainingRoom;
      
      // Cycle capacity
      if(availableSpace >= 60)
         cycleCapacity = "ROOM: HIGH";
      else if(availableSpace >= 30)
         cycleCapacity = "ROOM: MID";
      else
         cycleCapacity = "ROOM: LOW";
      
      // Geometric possibility assessment
      geoFullConvexity = (originToExtreme > atr * 6.0) && (flipzoneWidth < atr * 3.0);
      geoPartialConvexity = (originToExtreme > atr * 3.0) && (originToExtreme <= atr * 6.0);
      geoAbsorptionOnly = (originToExtreme > 0) && (originToExtreme <= atr * 3.0);
      
      // Zone precision
      if(flipzoneWidth > 0)
         zonePrecision = MathMax(100.0 - MathMin((flipzoneWidth / (atr * 0.5)) * 50.0, 100.0), 0.0);
   }
   
   //--- Geometric capacity score (P3-6)
   double GetCapacityScore(double atr)
   {
      double baseScore = geoFullConvexity ? 100.0 :
                         geoPartialConvexity ? 60.0 : 25.0;
      double widthFactor = (flipzoneWidth > 0 && atr > 0) ?
                           MathMax(0.5, 1.0 - flipzoneWidth / (atr * 4.0)) : 0.5;
      return Clamp(baseScore * widthFactor, 0, 100);
   }
};

//+------------------------------------------------------------------+
//| CBeliefEngine - Wave Intelligence Belief System (Section 12A)    |
//| EMA-smoothed belief scores for each lifecycle phase.             |
//+------------------------------------------------------------------+
class CBeliefEngine
{
private:
   double            m_alpha;          // EMA smoothing alpha
   
public:
   // Smoothed beliefs (persistent, EMA-updated each bar)
   SBeliefScores     beliefs;
   
   // Phase proximity scores
   double            proxExpansion;
   double            proxConvexity;
   double            proxCreation;
   double            proxAbsorption;
   double            proxRetracement;
   double            proxDemandReturn;
   
   CBeliefEngine()
   {
      m_alpha = 2.0 / (InpBeliefSmooth + 1.0);
      beliefs.Reset();
      proxExpansion = proxConvexity = proxCreation = 0;
      proxAbsorption = proxRetracement = proxDemandReturn = 0;
   }
   
   void Init()
   {
      m_alpha = 2.0 / (InpBeliefSmooth + 1.0);
      beliefs.Reset();
   }
   
   //--- Update beliefs from raw physics + observation scores
   void Update(SObservationScores &obs, SPhysicsState &phys,
               SPhaseSimilarity &sim, double waveProgress,
               double convexityMaturity, bool preConvEvidence,
               bool inductionEvidence, bool liquidityEvidence,
               int waveDir, double flipTop, double flipBot,
               double cycleHigh, double cycleLow, double currentClose,
               double liqHeat, bool liqSweepBull, bool liqSweepBear,
               bool closeInside)
   {
      // === RAW EXPANSION BELIEF ===
      double expPosMult = (waveProgress < 40) ? 1.20 : (waveProgress < 60) ? 0.80 : 0.50;
      double rawExp = Clamp(
         (obs.obsExpansion * 0.45 +
         ((phys.bullImpulse || phys.bearImpulse) ? 30.0 : 0.0) +
         (phys.efficiency > InpEffThresh * 1.1 ? 15.0 : 0.0) +
         sim.expansion * 0.10) * expPosMult,
         0, 100);
      
      // === RAW CONVEXITY BELIEF ===
      double convPosMult = (waveProgress >= 30 && waveProgress <= 65) ? 1.30 : 0.70;
      double rawConv = Clamp(
         (obs.obsDecay * 0.30 +
         obs.obsCurvature * 0.25 +
         (preConvEvidence ? 15.0 : 0.0) +
         (inductionEvidence ? 10.0 : 0.0) +
         (liquidityEvidence ? 5.0 : 0.0) +
         convexityMaturity * 0.08) * convPosMult,
         0, 100);
      
      // === RAW CREATION BELIEF ===
      double creatPosMult = (waveProgress >= 45 && waveProgress <= 68) ? 1.40 : 0.60;
      double nearCreation = 0;
      if(cycleHigh > 0 && waveDir == 1 && currentClose >= cycleHigh * 0.998)
         nearCreation = 20.0;
      if(cycleLow > 0 && waveDir == -1 && currentClose <= cycleLow * 1.002)
         nearCreation = 20.0;
      double rawCreat = Clamp(
         ((convexityMaturity > 50 ? convexityMaturity * 0.12 : 0.0) +
         (obs.obsDecay > 60 ? obs.obsDecay * 0.20 : 0.0) +
         (obs.obsLiquidity > 50 ? obs.obsLiquidity * 0.20 : 0.0) +
         (obs.obsAbsorption > 20 ? obs.obsAbsorption * 0.15 : 0.0) +
         nearCreation + sim.creation * 0.10) * creatPosMult,
         0, 100);
      
      // === RAW ABSORPTION BELIEF ===
      double rawAbs = Clamp(
         obs.obsAbsorption * 0.50 +
         (phys.efficiency < InpEffThresh * 0.6 ? 25.0 : 0.0) +
         (phys.displacement < InpDispThresh * 0.5 ? 15.0 : 0.0) +
         sim.absorption * 0.10,
         0, 100);
      
      // === RAW RETRACEMENT BELIEF ===
      double rawRetr = Clamp(
         (((waveDir == 1 && phys.bearImpulse) || (waveDir == -1 && phys.bullImpulse)) ? 45.0 : 0.0) +
         (rawAbs > 50 ? rawAbs * 0.30 : 0.0) +
         (obs.obsCurvature > 40 ? 15.0 : 0.0) +
         sim.retracement * 0.10,
         0, 100);
      
      // === RAW DEMAND RETURN BELIEF ===
      double rawDR = Clamp(
         (closeInside ? 35.0 : 0.0) +
         (rawRetr > 60 ? rawRetr * 0.30 : 0.0) +
         (liqHeat > 50 ? liqHeat * 0.15 : 0.0) +
         ((liqSweepBull || liqSweepBear) ? 20.0 : 0.0) +
         sim.demandReturn * 0.10,
         0, 100);
      
      // === EMA SMOOTH ===
      beliefs.expansion = beliefs.expansion + m_alpha * (rawExp - beliefs.expansion);
      beliefs.convexity = beliefs.convexity + m_alpha * (rawConv - beliefs.convexity);
      beliefs.creation = beliefs.creation + m_alpha * (rawCreat - beliefs.creation);
      beliefs.absorption = beliefs.absorption + m_alpha * (rawAbs - beliefs.absorption);
      beliefs.retracement = beliefs.retracement + m_alpha * (rawRetr - beliefs.retracement);
      beliefs.demandReturn = beliefs.demandReturn + m_alpha * (rawDR - beliefs.demandReturn);
      
      // Clamp final
      beliefs.expansion = Clamp(beliefs.expansion, 0, 100);
      beliefs.convexity = Clamp(beliefs.convexity, 0, 100);
      beliefs.creation = Clamp(beliefs.creation, 0, 100);
      beliefs.absorption = Clamp(beliefs.absorption, 0, 100);
      beliefs.retracement = Clamp(beliefs.retracement, 0, 100);
      beliefs.demandReturn = Clamp(beliefs.demandReturn, 0, 100);
      
      // === PHASE PROXIMITY (12B) ===
      proxExpansion = Clamp(
         sim.expansion * 0.50 +
         ((phys.bullImpulse || phys.bearImpulse) ? 25.0 : 0.0) +
         (waveProgress < 35 ? (35 - waveProgress) * 0.50 : 0.0) +
         obs.obsExpansion * 0.25, 0, 100);
      
      proxConvexity = Clamp(
         sim.preConv * 0.25 + sim.induction * 0.25 + sim.liquidity * 0.20 +
         (preConvEvidence ? 15.0 : 0.0) +
         (waveProgress >= 30 && waveProgress <= 65 ? 15.0 : 0.0), 0, 100);
      
      proxCreation = Clamp(
         sim.creation * 0.50 + nearCreation +
         (convexityMaturity > 60 ? convexityMaturity * 0.25 : 0.0), 0, 100);
      
      proxAbsorption = Clamp(
         sim.absorption * 0.50 + obs.obsAbsorption * 0.35 +
         (waveProgress >= 68 && waveProgress <= 80 ? 15.0 : 0.0), 0, 100);
      
      proxRetracement = Clamp(
         sim.retracement * 0.50 +
         (((waveDir == 1 && phys.bearImpulse) || (waveDir == -1 && phys.bullImpulse)) ? 30.0 : 0.0) +
         (waveProgress >= 78 && waveProgress <= 93 ? 20.0 : 0.0), 0, 100);
      
      proxDemandReturn = Clamp(
         sim.demandReturn * 0.50 +
         (closeInside ? 30.0 : 0.0) +
         (waveProgress >= 90 ? 20.0 : 0.0), 0, 100);
   }
};

//+------------------------------------------------------------------+
//| CHypothesisEngine - Hypothesis & Prediction (Sections 12D-12F)   |
//+------------------------------------------------------------------+
class CHypothesisEngine
{
public:
   // Hypothesis scores (normalized 0-100)
   double            hypLateExpansion;
   double            hypTerminalConvexity;
   double            hypCreationForming;
   double            hypAbsorptionActive;
   double            hypRetracementActive;
   double            hypDemandReturn;
   
   // Primary hypothesis (from IE1A, display only)
   ENUM_HYPOTHESIS_FAMILY primaryHypothesis;
   double            primaryHypConf;
   
   // Prediction
   string            expectedNextPhase;
   double            expectedNextProb;
   
   CHypothesisEngine()
   {
      hypLateExpansion = hypTerminalConvexity = hypCreationForming = 0;
      hypAbsorptionActive = hypRetracementActive = hypDemandReturn = 0;
      primaryHypothesis = HYP_EXPANSION;
      primaryHypConf = 0;
      expectedNextPhase = "Expansion";
      expectedNextProb = 50;
   }
   
   //--- Update hypotheses
   void Update(SBeliefScores &beliefs, double waveProgress, double waveModelFit,
               double convexityMaturity, SPhaseSimilarity &sim,
               double posDistToCreation, ENUM_LIFECYCLE_PHASE ie1aPhase,
               bool m1AbsEmer, bool m1ConvEmer, bool m1LiqEmer,
               int waveDir, SPhysicsState &phys, SObservationScores &obs,
               bool closeInside, double liqHeat, bool liqSweepBull, bool liqSweepBear,
               int htfAlign)
   {
      double fitMult = MathMax(0.60, waveModelFit / 100.0);
      
      // === HYPOTHESIS SCORES (12D) ===
      hypLateExpansion = Clamp((
         beliefs.expansion * 0.35 +
         (waveProgress < 38 ? (38 - waveProgress) * 0.80 : 0.0) +
         (convexityMaturity < 30 ? (30 - convexityMaturity) * 0.30 : 0.0) +
         sim.expansion * 0.20) * fitMult / 105.0 * 100.0, 0, 100);
      
      hypTerminalConvexity = Clamp((
         beliefs.convexity * 0.30 +
         (convexityMaturity > 50 ? convexityMaturity * 0.25 : 0.0) +
         (waveProgress >= 38 && waveProgress <= 62 ? 20.0 : 0.0) +
         (sim.induction + sim.liquidity) * 0.10 +
         (posDistToCreation < 25 ? (25 - posDistToCreation) * 0.50 : 0.0)
         ) * fitMult / 108.0 * 100.0, 0, 100);
      
      hypCreationForming = Clamp((
         beliefs.creation * 0.40 +
         (convexityMaturity > 65 ? (convexityMaturity - 65) * 0.40 : 0.0) +
         (posDistToCreation < 15 ? (15 - posDistToCreation) * 1.50 : 0.0) +
         sim.creation * 0.20) * fitMult / 97.0 * 100.0, 0, 100);
      
      hypAbsorptionActive = Clamp((
         beliefs.absorption * 0.45 +
         (waveProgress >= 68 && waveProgress <= 80 ? 20.0 : 0.0) +
         sim.absorption * 0.25 +
         (m1AbsEmer ? 10.0 : 0.0)) * fitMult / 100.0 * 100.0, 0, 100);
      
      hypRetracementActive = Clamp((
         beliefs.retracement * 0.45 +
         (waveProgress >= 78 && waveProgress <= 92 ? 20.0 : 0.0) +
         sim.retracement * 0.25 +
         (((waveDir == 1 && phys.bearImpulse) || (waveDir == -1 && phys.bullImpulse)) ? 10.0 : 0.0)
         ) * fitMult / 100.0 * 100.0, 0, 100);
      
      hypDemandReturn = Clamp((
         beliefs.demandReturn * 0.45 +
         (waveProgress >= 88 ? (waveProgress - 88) * 1.20 : 0.0) +
         sim.demandReturn * 0.25 +
         (closeInside ? 15.0 : 0.0)) * fitMult / 100.0 * 100.0, 0, 100);
      
      // === PRIMARY HYPOTHESIS (from IE1A canonical phase) ===
      primaryHypothesis = PhaseToHypFamily(ie1aPhase);
      switch(primaryHypothesis)
      {
         case HYP_EXPANSION:         primaryHypConf = hypLateExpansion; break;
         case HYP_CONVEXITY_FORMING: primaryHypConf = hypTerminalConvexity; break;
         case HYP_CREATION_FORMING:  primaryHypConf = hypCreationForming; break;
         case HYP_ABSORPTION:        primaryHypConf = hypAbsorptionActive; break;
         case HYP_RETRACEMENT:       primaryHypConf = hypRetracementActive; break;
         case HYP_DEMAND_SUPPLY_RET: primaryHypConf = hypDemandReturn; break;
      }
      
      // === PREDICTION ENGINE (12E) ===
      CalcPredictions(beliefs, waveProgress, convexityMaturity, obs, phys,
                      m1ConvEmer, m1LiqEmer, m1AbsEmer, waveDir, htfAlign,
                      closeInside, liqHeat, liqSweepBull, liqSweepBear,
                      posDistToCreation);
   }
   
private:
   void CalcPredictions(SBeliefScores &beliefs, double wp, double cm,
                        SObservationScores &obs, SPhysicsState &phys,
                        bool m1Conv, bool m1Liq, bool m1Abs,
                        int waveDir, int htfAlign, bool closeInside,
                        double liqHeat, bool liqSweepBull, bool liqSweepBear,
                        double posDistCreation)
   {
      double predExp = (wp < 35 ? (35 - wp) * 1.0 : 0) +
                       (beliefs.expansion > 55 ? beliefs.expansion * 0.30 : 0) +
                       (cm < 25 ? 20 : 0) +
                       (posDistCreation > 30 ? 15 : 0) +
                       (htfAlign == waveDir && waveDir != 0 ? 15 : 0);
      
      double predConv = (wp >= 25 && wp <= 60 ? 30 : 0) +
                        (cm > 20 ? cm * 0.30 : 0) +
                        (obs.obsDecay > 40 ? 20 : 0) +
                        (m1Conv ? 15 : 0);
      
      double predCreat = (cm > 55 ? (cm - 55) * 1.20 : 0) +
                         (posDistCreation < 20 ? (20 - posDistCreation) * 2.0 : 0) +
                         (obs.obsLiquidity > 55 ? 20 : 0) +
                         ((liqSweepBull || liqSweepBear) ? 15 : 0) +
                         (m1Liq ? 10 : 0);
      
      double predAbs = (predCreat > 50 ? predCreat * 0.40 : 0) +
                       (obs.obsAbsorption > 35 ? obs.obsAbsorption * 0.30 : 0) +
                       (m1Abs ? 20 : 0) +
                       (wp >= 60 && wp <= 78 ? 15 : 0);
      
      double predRetr = (beliefs.absorption > 45 ? beliefs.absorption * 0.35 : 0) +
                        (((waveDir == 1 && phys.bearMicroImpulse) ||
                          (waveDir == -1 && phys.bullMicroImpulse)) ? 25 : 0) +
                        (wp >= 72 && wp <= 90 ? 20 : 0) +
                        (obs.physicsConsensus < 40 ? 10 : 0);
      
      double predDR = (beliefs.retracement > 45 ? beliefs.retracement * 0.35 : 0) +
                      ((liqSweepBull || liqSweepBear) ? 20 : 0) +
                      (wp >= 88 ? (wp - 88) * 1.20 : 0);
      
      // Winner
      double maxPred = MathMax(predExp, MathMax(predConv, MathMax(predCreat,
                       MathMax(predAbs, MathMax(predRetr, predDR)))));
      
      if(predDR >= maxPred)
         expectedNextPhase = (waveDir == -1) ? "Supply Return" : "Demand Return";
      else if(predRetr >= maxPred)
         expectedNextPhase = "Retracement";
      else if(predAbs >= maxPred)
         expectedNextPhase = "Absorption";
      else if(predCreat >= maxPred)
         expectedNextPhase = (waveDir == -1) ? "New Low" : "New High";
      else if(predConv >= maxPred)
         expectedNextPhase = "Expansion Pre-Convexity";
      else
         expectedNextPhase = "Expansion";
      
      expectedNextProb = (maxPred > 0) ?
         Clamp(maxPred / (maxPred + 30.0) * 100.0, 0, 95) : 50.0;
   }
};

//+------------------------------------------------------------------+
//| CPredictionValidator - Validation & Confidence (12F-12H)         |
//+------------------------------------------------------------------+
class CPredictionValidator
{
private:
   int               m_predOutcomes[MAX_PRED_OUTCOMES];
   int               m_predTotalIdx;
   string            m_lastExpected;
   string            m_lastIE1APhase;
   
   double CalcAccuracy(int n)
   {
      int cnt = MathMin(n, m_predTotalIdx);
      if(cnt <= 0) return 50.0;
      int sum = 0;
      int start = MathMax(0, m_predTotalIdx - cnt);
      for(int i = start; i < m_predTotalIdx; i++)
         sum += m_predOutcomes[i % MAX_PRED_OUTCOMES];
      return (double)sum / cnt * 100.0;
   }
   
public:
   double            predAcc10;
   double            predAcc25;
   double            predReliability;
   double            modelConfidence;
   double            waveDeviation;
   bool              deviationAlert;
   
   CPredictionValidator()
   {
      ArrayInitialize(m_predOutcomes, 0);
      m_predTotalIdx = 0;
      m_lastExpected = "Point 4 Origin";
      m_lastIE1APhase = "Point 4 Origin";
      predAcc10 = predAcc25 = 50;
      predReliability = 50;
      modelConfidence = 50;
      waveDeviation = 0;
      deviationAlert = false;
   }
   
   //--- Update validation on phase transition
   void Update(string currentIE1APhase, string expectedNextPhase,
               double physicsConsensus, int htfAlign, int waveDir,
               int dirTF1, int dirTF2, ENUM_HYPOTHESIS_FAMILY hypFamily,
               double efficiency, SObservationScores &obs)
   {
      // Detect phase transition
      bool transition = (currentIE1APhase != m_lastIE1APhase);
      bool succeeded = transition && (currentIE1APhase == m_lastExpected);
      
      if(transition)
      {
         m_predOutcomes[m_predTotalIdx % MAX_PRED_OUTCOMES] = succeeded ? 1 : 0;
         m_predTotalIdx++;
      }
      
      m_lastExpected = expectedNextPhase;
      m_lastIE1APhase = currentIE1APhase;
      
      // Accuracy scores
      predAcc10 = CalcAccuracy(10);
      predAcc25 = CalcAccuracy(25);
      predReliability = predAcc10 * 0.4 + predAcc25 * 0.3 +
                        CalcAccuracy(50) * 0.2 + CalcAccuracy(100) * 0.1;
      
      // === ADAPTIVE CONFIDENCE (12G) ===
      double confIncrease = (succeeded ? 3.0 : 0.0) +
                            (physicsConsensus > 70 ? 2.0 : 0.0) +
                            (htfAlign == waveDir && waveDir != 0 ? 1.5 : 0.0) +
                            (dirTF1 == dirTF2 && dirTF1 != 0 ? 1.0 : 0.0);
      
      double confDecrease = (transition && !succeeded ? 2.0 : 0.0) +
                            (obs.physicsDiff > 60 ? 2.0 : 0.0) +
                            (htfAlign != waveDir && waveDir != 0 ? 1.5 : 0.0) +
                            (dirTF1 != dirTF2 && dirTF1 != 0 && dirTF2 != 0 ? 1.0 : 0.0);
      
      modelConfidence = Clamp(
         modelConfidence + confIncrease - confDecrease -
         InpConfDecayRate * (modelConfidence - 50.0),
         10, 100);
      
      // === WAVE DEVIATION (12H) ===
      double idealExp = (hypFamily == HYP_EXPANSION) ? 0.85 : 0.30;
      double idealConv = (hypFamily == HYP_CONVEXITY_FORMING) ? 0.70 : 0.20;
      double idealAbs = (hypFamily == HYP_ABSORPTION) ? 0.70 : 0.15;
      
      double devRaw = MathAbs(efficiency - idealExp) * 40.0 +
                      MathAbs(obs.obsDecay / 100.0 - idealConv) * 30.0 +
                      MathAbs(obs.obsAbsorption / 100.0 - idealAbs) * 30.0;
      
      waveDeviation = Clamp(devRaw * 100.0, 0, 100);
      deviationAlert = (waveDeviation > InpDevReinterpThresh);
   }
};

//+------------------------------------------------------------------+
//| CConvexityMaturityEngine - Tracks convexity development (12-CM)  |
//+------------------------------------------------------------------+
class CConvexityMaturityEngine
{
private:
   double            m_smoothed;
   double            m_alpha;
   
public:
   double            value;            // 0-100 current convexity maturity
   string            stage;            // "Early" / "Developing" / "Mature" / "Terminal"
   
   CConvexityMaturityEngine()
   {
      m_smoothed = 0;
      m_alpha = 2.0 / (InpBeliefSmooth + 1.0);
      value = 0;
      stage = "Early Convexity";
   }
   
   void Update(SObservationScores &obs, SPhysicsState &phys,
               bool inductionEvidence, bool preConvEvidence,
               double liqHeat, bool liqSweepBull, bool liqSweepBear)
   {
      // Expansion weakness score
      double expWeak = Clamp(
         (phys.efficiency < InpEffThresh ? (1.0 - phys.efficiency / InpEffThresh) * 40.0 : 0) +
         obs.obsDecay * 0.30 +
         (phys.velDecay70 ? 20.0 : 0.0), 0, 100);
      
      // Induction maturity score
      double indMat = Clamp(
         (inductionEvidence ? 35.0 : 0.0) +
         obs.obsCurvature * 0.35 +
         (preConvEvidence ? 20.0 : 0.0) +
         (phys.displacement > InpDispThresh * 1.2 &&
          (phys.bullMomDecay || phys.bearMomDecay) ? 10.0 : 0.0), 0, 100);
      
      // Liquidity maturity score
      double liqMat = Clamp(
         obs.obsLiquidity * 0.50 +
         ((liqSweepBull || liqSweepBear) ? 30.0 : 0.0) +
         (liqHeat > 60 ? 20.0 : liqHeat > 30 ? 10.0 : 0.0), 0, 100);
      
      // Combined raw
      double raw = Clamp(expWeak * 0.35 + indMat * 0.35 + liqMat * 0.30, 0, 100);
      
      // EMA smooth
      m_smoothed = m_smoothed + m_alpha * (raw - m_smoothed);
      value = Clamp(m_smoothed, 0, 100);
      
      // Stage classification
      if(value >= 80)      stage = "Terminal Convexity";
      else if(value >= 50) stage = "Mature Convexity";
      else if(value >= 20) stage = "Developing Conv";
      else                 stage = "Early Convexity";
   }
};

//+------------------------------------------------------------------+
//| CScoringEngine - Entry scoring & Bayesian model (Sections 15-16) |
//+------------------------------------------------------------------+
class CScoringEngine
{
public:
   SEntryScoring     scores;
   
   CScoringEngine() { scores.Reset(); }
   
   //--- Calculate continuation probability (Section 15)
   void CalcContProb(double flipzoneScore, double convScore, double energy,
                     double efficiency, double atr, double close_price)
   {
      double sStruct = flipzoneScore * 0.30;
      double sConv = Clamp(convScore * 0.25, 0, 25);
      double sEnergy = Clamp(energy * 10.0, 0, 20);
      double sEff = efficiency * 15.0;
      double sVol = Clamp((atr / MathMax(close_price, 1e-10)) * 1000.0, 0, 10);
      
      scores.contProb = Clamp(sStruct + sConv + sEnergy + sEff + sVol, 0, 100);
      
      if(scores.contProb > 90) scores.grade = "A+";
      else if(scores.contProb > 80) scores.grade = "A";
      else if(scores.contProb > 70) scores.grade = "B";
      else if(scores.contProb > 60) scores.grade = "C";
      else scores.grade = "D";
   }
   
   //--- Calculate buy/sell scores (Section 18)
   void CalcBuySell(double efficiency, double displacement, double dispThresh,
                    double momentum, double acceleration, int structBias,
                    int htfAlign, double wDensity, bool closeInside,
                    double inducConfidence, int flipzoneStages, double beliefBonus,
                    double modelConfidence, int fractalStackDir, double fractalCtxScore)
   {
      double baseTrend = efficiency * 30;
      double impulseScore = (displacement > dispThresh) ? 20.0 : 0.0;
      double momScore = (momentum > 0) ? 10.0 : -10.0;
      double accScore = (acceleration > 0) ? 10.0 : -10.0;
      double structScore = (structBias == 1) ? 20.0 : (structBias == -1) ? -20.0 : 0.0;
      double htfScore = (htfAlign == 1) ? 20.0 : (htfAlign == -1) ? -20.0 : 0.0;
      double liqScore = (wDensity < 0.5) ? 10.0 : -5.0;
      double zoneScore = closeInside ? 15.0 : 0.0;
      double inducScore = (inducConfidence > 0) ? 10.0 : (inducConfidence < 0) ? -10.0 : 0.0;
      double fzStageScore = flipzoneStages * 6.0;
      
      double confMult = MathMax(0.7, MathMin(modelConfidence / 100.0 * 1.3, 1.3));
      
      scores.buyScore = (baseTrend + impulseScore +
         MathMax(momScore, 0.0) + MathMax(accScore, 0.0) +
         MathMax(structScore, 0.0) + MathMax(htfScore, 0.0) +
         liqScore + zoneScore + MathMax(inducScore, 0.0) + fzStageScore + beliefBonus +
         (fractalStackDir == 1 ? fractalCtxScore * 0.30 : 0.0)) * confMult;
      
      scores.sellScore = (baseTrend + impulseScore +
         MathMax(-momScore, 0.0) + MathMax(-accScore, 0.0) +
         MathMax(-structScore, 0.0) + MathMax(-htfScore, 0.0) +
         liqScore + zoneScore + MathMax(-inducScore, 0.0) + fzStageScore + beliefBonus +
         (fractalStackDir == -1 ? fractalCtxScore * 0.30 : 0.0)) * confMult;
      
      scores.netEdge = scores.buyScore - scores.sellScore;
   }
   
   //--- Calculate Bayesian probability (Section 16)
   double CalcBayesian(int structBias, int waveDir, double velocity, double acceleration,
                       double liqHeat, int htfAlign, double displacement, double dispThresh,
                       double obFreshness, double inducConfidence, int flipzoneStages)
   {
      double bayesStruct = (structBias == waveDir) ? 0.90 : (structBias == 0) ? 0.50 : 0.15;
      
      double bayesMom = ((waveDir == 1 && velocity > 0 && acceleration > 0) ||
                         (waveDir == -1 && velocity < 0 && acceleration < 0)) ? 0.85 :
                        ((waveDir == 1 && velocity > 0) ||
                         (waveDir == -1 && velocity < 0)) ? 0.60 : 0.30;
      
      double bayesLiq = (liqHeat > 70) ? 0.80 : (liqHeat > 30) ? 0.55 : 0.35;
      double bayesHTF = (htfAlign == waveDir && htfAlign != 0) ? 0.90 : (htfAlign == 0) ? 0.55 : 0.20;
      double bayesDisp = (displacement > dispThresh * 1.5) ? 0.85 : (displacement > dispThresh) ? 0.65 : 0.35;
      double bayesOB = (obFreshness > 0.7) ? 0.80 : (obFreshness > 0.4) ? 0.60 : 0.35;
      double bayesInduc = (inducConfidence > 0) ? 0.90 : (inducConfidence < 0) ? 0.20 : 0.50;
      double bayesFZ = (flipzoneStages >= 4) ? 0.92 :
                       (flipzoneStages >= 3) ? 0.75 :
                       (flipzoneStages >= 2) ? 0.58 :
                       (flipzoneStages >= 1) ? 0.42 : 0.25;
      
      // Weights
      double w[] = {0.15, 0.14, 0.10, 0.14, 0.11, 0.07, 0.12, 0.17};
      double probs[] = {bayesStruct, bayesMom, bayesLiq, bayesHTF,
                        bayesDisp, bayesOB, bayesInduc, bayesFZ};
      
      double logOdds = 0;
      for(int i = 0; i < 8; i++)
      {
         double p = MathMax(probs[i], 1e-10);
         logOdds += w[i] * MathLog(p / MathMax(1.0 - p, 1e-10));
      }
      
      scores.bayesFinalProb = 1.0 / (1.0 + MathExp(-logOdds)) * 100.0;
      return scores.bayesFinalProb;
   }
};

#endif // LETRA38_INTELLIGENCE_MQH
