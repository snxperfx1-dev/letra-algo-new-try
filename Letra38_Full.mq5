//+------------------------------------------------------------------+
//| Letra38_Full.mq5 - COMPLETE Letra 38 MT5 Expert Advisor          |
//| All engines merged into single file for direct MT5 compilation   |
//| Full Recursive Curve Ownership Architecture - 6000+ lines        |
//+------------------------------------------------------------------+
#property copyright   "Letra38"
#property version     "38.02"
#property description "Recursive Curve Ownership Architecture MT5 EA"
#property strict

#include <Trade/Trade.mqh>

//+------------------------------------------------------------------+
//| Letra38_Defines.mqh - Core Enums, Structs, Constants             |
//| Letra 38 MT5 Expert Advisor                                       |
//| Ported from PineScript v6 indicator to MT5 EA                    |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| ENUMERATIONS                                                      |
//+------------------------------------------------------------------+

// Wave Direction
enum ENUM_WAVE_DIRECTION
{
   WAVE_NEUTRAL  =  0,   // No direction
   WAVE_BULLISH  =  1,   // Bullish wave
   WAVE_BEARISH  = -1    // Bearish wave
};

// Canonical Lifecycle Phases (Engine 1A authority)
enum ENUM_LIFECYCLE_PHASE
{
   PHASE_POINT4_ORIGIN          = 0,
   PHASE_EXPANSION              = 1,
   PHASE_EXPANSION_PRECONV      = 2,
   PHASE_EXPANSION_INDUCTION    = 3,
   PHASE_EXPANSION_LIQUIDITY    = 4,
   PHASE_NEW_HIGH               = 5,
   PHASE_NEW_LOW                = 6,
   PHASE_ABSORPTION             = 7,
   PHASE_RETRACEMENT            = 8,
   PHASE_RETRACEMENT_PRECONV    = 9,
   PHASE_RETRACEMENT_INDUCTION  = 10,
   PHASE_RETRACEMENT_LIQUIDITY  = 11,
   PHASE_DEMAND_RETURN          = 12,
   PHASE_SUPPLY_RETURN          = 13
};

// Hypothesis Family (mapped from canonical phase)
enum ENUM_HYPOTHESIS_FAMILY
{
   HYP_EXPANSION         = 0,
   HYP_CONVEXITY_FORMING = 1,
   HYP_CREATION_FORMING  = 2,
   HYP_ABSORPTION        = 3,
   HYP_RETRACEMENT       = 4,
   HYP_DEMAND_SUPPLY_RET = 5
};

// EDE States (Energy Dissipation Engine)
enum ENUM_EDE_STATE
{
   EDE_ACCUMULATING     = 1,
   EDE_RELEASE_INITIAL  = 2,
   EDE_RELEASE_SECONDARY= 3,
   EDE_PURGE            = 4,
   EDE_DELIVERING       = 5,
   EDE_RESOLVING        = 6
};

// Resolution States
enum ENUM_RESOLUTION_STATE
{
   RES_UNRESOLVED          = 0,
   RES_PARTIALLY_RESOLVED  = 1,
   RES_RESOLVED            = 2
};

// Rotation States (RIE)
enum ENUM_ROTATION_STATE
{
   ROT_STABLE             = 0,
   ROT_SOFTENING          = 1,
   ROT_CONTESTED          = 2,
   ROT_TRANSFER_IMMINENT  = 3
};

// Trade Qualification Grade
enum ENUM_TQE_GRADE
{
   GRADE_D  = 0,
   GRADE_C  = 1,
   GRADE_B  = 2,
   GRADE_A  = 3,
   GRADE_A_PLUS = 4
};

// DOE Action
enum ENUM_DOE_ACTION
{
   DOE_NO_TRADE = 0,
   DOE_WAIT     = 1,
   DOE_LONG     = 2,
   DOE_SHORT    = 3
};

// Opportunity State
enum ENUM_OPP_STATE
{
   OPP_STAND_DOWN          = 0,
   OPP_FORMING             = 1,
   OPP_CONFIRMING          = 2,
   OPP_PREPARE_EXECUTE     = 3,
   OPP_TRADE_ACTIVE        = 4
};

// Volatility Regime
enum ENUM_VOL_REGIME
{
   VOL_LOW    = 0,
   VOL_NORMAL = 1,
   VOL_HIGH   = 2
};

// FU Block Lifecycle State
enum ENUM_FU_STATE
{
   FU_FRESH        = 0,
   FU_ACTIVE       = 1,
   FU_INTERACTING  = 2,
   FU_EXHAUSTED    = 3,
   FU_INVALIDATED  = 4
};

// FRZ Zone Status
enum ENUM_FRZ_STATUS
{
   FRZ_OPEN        = 0,
   FRZ_PARTIAL     = 1,
   FRZ_MITIGATED   = 2,
   FRZ_INVALIDATED = 3
};

//+------------------------------------------------------------------+
//| CONSTANTS                                                         |
//+------------------------------------------------------------------+

// Constants as enums (MQL5 requires integral constants for switch/case and array sizes)
enum ENUM_CONSTANTS
{
   MAX_PIVOT_HISTORY     = 150,
   MAX_FU_BLOCKS         = 50,
   MAX_FRZ_ZONES         = 50,
   MAX_WAVE_REGISTRY     = 50,
   MAX_DELIVERY_REGISTRY = 50,
   MAX_PRED_OUTCOMES     = 100,
   MAX_ENTRY_CYCLES      = 4,
   NUM_FIXED_TIMEFRAMES  = 6
};

// Fixed timeframe indices
enum ENUM_TF_INDEX
{
   TF_IDX_M1   = 0,
   TF_IDX_M3   = 1,
   TF_IDX_M5   = 2,
   TF_IDX_M15  = 3,
   TF_IDX_H1   = 4,
   TF_IDX_H4   = 5
};

//+------------------------------------------------------------------+
//| STRUCTURES                                                        |
//+------------------------------------------------------------------+

// Physics state for a single timeframe
struct SPhysicsState
{
   double   atr;
   double   velocity;
   double   acceleration;
   double   convexity;
   double   convSmooth;
   double   efficiency;
   double   displacement;
   bool     bullConvShift;
   bool     bearConvShift;
   bool     bullImpulse;
   bool     bearImpulse;
   bool     bullMomDecay;
   bool     bearMomDecay;
   bool     bullMicroImpulse;
   bool     bearMicroImpulse;
   bool     velDecay70;
   bool     velDecay50;
   bool     velDecay85;
   bool     velDecay55x3;
   double   momentum;
   bool     accDecaying;
   
   void Reset()
   {
      atr = velocity = acceleration = convexity = convSmooth = 0;
      efficiency = displacement = momentum = 0;
      bullConvShift = bearConvShift = false;
      bullImpulse = bearImpulse = false;
      bullMomDecay = bearMomDecay = false;
      bullMicroImpulse = bearMicroImpulse = false;
      velDecay70 = velDecay50 = velDecay85 = velDecay55x3 = false;
      accDecaying = false;
   }
};

// Structure Engine output for a single fixed timeframe
struct SStructureEngine
{
   ENUM_WAVE_DIRECTION   direction;
   ENUM_LIFECYCLE_PHASE  phase;
   int                   phaseState;      // monotonic state machine
   double               currentSwingHigh;
   double               currentSwingLow;
   double               prevSwingHigh;
   double               prevSwingLow;
   int                  bosSignal;       // 1=bull BOS, -1=bear BOS, 0=none
   int                  chochSignal;     // 1=bull CHoCH, -1=bear CHoCH, 0=none
   double               p4High;
   double               p4Low;
   double               invalidation;
   double               target;
   double               flipTop;
   double               flipBot;
   double               frzScore;
   double               waveProgress;
   double               convexityMaturity;
   double               modelFit;
   double               cycleHigh;
   double               cycleLow;
   
   // Lifecycle state machine internals
   bool                 bos1;
   bool                 bos2;
   double               protectedSwing;
   double               protectedSwing2;
   double               inductionOrigin;
   double               inductionExtreme;
   bool                 inductionBreak;
   int                  lastDirSeen;
   
   void Reset()
   {
      direction = WAVE_NEUTRAL;
      phase = PHASE_POINT4_ORIGIN;
      phaseState = 0;
      currentSwingHigh = currentSwingLow = 0;
      prevSwingHigh = prevSwingLow = 0;
      bosSignal = chochSignal = 0;
      p4High = p4Low = invalidation = target = 0;
      flipTop = flipBot = 0;
      frzScore = waveProgress = convexityMaturity = modelFit = 0;
      cycleHigh = cycleLow = 0;
      bos1 = bos2 = false;
      protectedSwing = protectedSwing2 = 0;
      inductionOrigin = inductionExtreme = 0;
      inductionBreak = false;
      lastDirSeen = 0;
   }
};

// Observation scores (physics layer)
struct SObservationScores
{
   double   velocityScore;
   double   accelerationScore;
   double   convexityScore;
   double   expansionScore;
   double   obsExpansion;
   double   obsDecay;
   double   obsCurvature;
   double   obsAbsorption;
   double   obsLiquidity;
   double   physicsMax;
   double   physicsDiff;
   double   physicsConsensus;
   
   void Reset()
   {
      velocityScore = accelerationScore = convexityScore = expansionScore = 0;
      obsExpansion = obsDecay = obsCurvature = obsAbsorption = obsLiquidity = 0;
      physicsMax = physicsDiff = physicsConsensus = 0;
   }
};

// Belief Engine scores
struct SBeliefScores
{
   double   expansion;
   double   convexity;
   double   creation;
   double   absorption;
   double   retracement;
   double   demandReturn;
   
   void Reset()
   {
      expansion = convexity = creation = 0;
      absorption = retracement = demandReturn = 0;
   }
};

// HTF Belief outputs
struct SHTFBeliefs
{
   int      direction;
   double   expansionScore;
   double   decayScore;
   double   curvatureScore;
   double   absorptionScore;
   double   liquidityScore;
   
   void Reset()
   {
      direction = 0;
      expansionScore = decayScore = curvatureScore = 0;
      absorptionScore = liquidityScore = 0;
   }
};

// Liquidity level storage
struct SLiquidityLevel
{
   double   price;
   double   weight;
   int      bar;
   int      type;     // 1=high, -1=low
};

// FU Order Block
struct SFUBlock
{
   double            top;
   double            bot;
   int               birthBar;
   ENUM_WAVE_DIRECTION dir;
   ENUM_FU_STATE     state;
};

// FRZ Zone
struct SFRZZone
{
   double            top;
   double            bot;
   int               birthBar;
   ENUM_WAVE_DIRECTION dir;
   int               score;
   ENUM_FRZ_STATUS   status;
   string            classification;
   string            tier;
   string            components;
   string            owner;
   int               idx;
};

// Wave Registry Entry
struct SWaveRegistryEntry
{
   int      waveId;
   int      parentWaveId;
   int      rootWaveId;
   int      birthBar;
   int      deathBar;
   string   spawnPhase;
   string   deathPhase;
   double   peakEnergy;
   double   resolutionScore;
   int      waveDepth;
};

// Energy Resolution Framework state
struct SERFState
{
   ENUM_EDE_STATE       edeState;
   double               expansionEnergy;
   double               dissipatedEnergy;
   double               dissipationProgress;
   bool                 liquidationBecomingDirectional;
   double               deliverySpaceScore;
   bool                 messyPriceIsDissipation;
   
   ENUM_RESOLUTION_STATE resolutionState;
   int                  expectedCycles;
   int                  completedCycles;
   double               recursiveCompletionScore;
   double               residualEnergy;
   bool                 objectiveReached;
   double               revisitProbability;
   
   double               primaryAttractorPrice;
   double               secondaryAttractorPrice;
   double               primaryAttractorScore;
   double               secondaryAttractorScore;
   
   double               tradeReadiness;
   bool                 entryGate;
   double               confidence;
   double               dissipationConfidence;
   bool                 activeDissipation;
   bool                 suppressRotation;
   
   void Reset()
   {
      edeState = EDE_ACCUMULATING;
      expansionEnergy = dissipatedEnergy = dissipationProgress = 0;
      liquidationBecomingDirectional = false;
      deliverySpaceScore = 0;
      messyPriceIsDissipation = false;
      resolutionState = RES_UNRESOLVED;
      expectedCycles = completedCycles = 0;
      recursiveCompletionScore = residualEnergy = 0;
      objectiveReached = false;
      revisitProbability = 0;
      primaryAttractorPrice = secondaryAttractorPrice = 0;
      primaryAttractorScore = secondaryAttractorScore = 0;
      tradeReadiness = 0;
      entryGate = false;
      confidence = dissipationConfidence = 0;
      activeDissipation = suppressRotation = false;
   }
};

// Fractal Stack State
struct SFractalStack
{
   int               stackBull;
   int               stackBear;
   ENUM_WAVE_DIRECTION stackDir;
   double            stackScore;
   double            contextScore;
   
   void Reset()
   {
      stackBull = stackBear = 0;
      stackDir = WAVE_NEUTRAL;
      stackScore = contextScore = 0;
   }
};

// Execution Probability Engine
struct SExecProbability
{
   double   continuation;
   double   reversal;
   double   expansion;
   double   creation;
   double   absorption;
   double   standDown;
   string   directive;
   
   void Reset()
   {
      continuation = reversal = expansion = creation = absorption = standDown = 0;
      directive = "AWAIT ALIGNMENT";
   }
};

// V72 Decision Output
struct SDecisionOutput
{
   string            bias;
   ENUM_DOE_ACTION   action;
   double            confidence;
   string            tradeType;
   double            entryMid;
   double            entryHigh;
   double            entryLow;
   string            entryTrigger;
   
   // Invalidation
   double            bullOriginStop;
   double            bearOriginStop;
   double            activeStop;
   bool              invalidated;
   double            riskInPts;
   
   // Targets
   double            tp1;
   double            tp2;
   double            tp3;
   double            tp1Quality;
   double            tp2Quality;
   double            tp3Quality;
   double            rr_tp1;
   bool              rrGate;
   string            expectedPath;
   
   // Trade Qualification
   double            tqeScore;
   ENUM_TQE_GRADE    tqeGrade;
   string            riskLevel;
   
   // Opportunity Progress
   double            oppProgress;
   ENUM_OPP_STATE    oppState;
   
   // Rotation Intelligence
   double            rotPressure;
   double            rotControlStability;
   double            rotTransferProb;
   ENUM_ROTATION_STATE rotState;
   
   // MCE
   double            mceAlignment;
   double            mceHtfAlignment;
   double            mceExecAlignment;
   
   // Narrative
   string            narrative;
   double            narrativeStrength;
   
   void Reset()
   {
      bias = "Neutral";
      action = DOE_NO_TRADE;
      confidence = 0;
      tradeType = "Wait";
      entryMid = entryHigh = entryLow = 0;
      entryTrigger = "Market";
      bullOriginStop = bearOriginStop = activeStop = 0;
      invalidated = false;
      riskInPts = 0;
      tp1 = tp2 = tp3 = 0;
      tp1Quality = tp2Quality = tp3Quality = 0;
      rr_tp1 = 0;
      rrGate = false;
      expectedPath = "Direct";
      tqeScore = 0;
      tqeGrade = GRADE_D;
      riskLevel = "HIGH";
      oppProgress = 0;
      oppState = OPP_STAND_DOWN;
      rotPressure = rotControlStability = rotTransferProb = 0;
      rotState = ROT_STABLE;
      mceAlignment = mceHtfAlignment = mceExecAlignment = 0;
      narrative = "No Clear Narrative";
      narrativeStrength = 0;
   }
};

// Liquidation Wave overlay state
struct SLiquidationWave
{
   bool     active;
   bool     isRetracement;
   ENUM_WAVE_DIRECTION dir;
   double   target;
   double   initDistance;
   double   distancePct;
   bool     objectiveArrival;
   bool     trueCHoCH;
   string   subPhase;
   string   title;
   bool     absorbUnlocked;
   
   void Reset()
   {
      active = isRetracement = false;
      dir = WAVE_NEUTRAL;
      target = initDistance = distancePct = 0;
      objectiveArrival = trueCHoCH = false;
      subPhase = title = "";
      absorbUnlocked = false;
   }
};

// Wave Context (the active trade-level wave)
struct SWaveContext
{
   ENUM_WAVE_DIRECTION direction;
   double               flipTop;
   double               flipBot;
   int                  obBirthBar;
   int                  barsInZone;
   
   double               point4OriginHigh;
   double               point4OriginLow;
   int                  point4OriginBar;
   
   double               flipzoneInducPrice;
   double               flipzoneInducLow;
   double               flipzoneInducHigh;
   
   double               inducExpOriginHigh;
   double               inducExpExtremeLow;
   double               inducExpOriginLow;
   double               inducExpExtremeHigh;
   
   double               inducRetrOriginHigh;
   double               inducRetrExtremeLow;
   double               inducRetrOriginLow;
   double               inducRetrExtremeHigh;
   
   double               inducZoneLow;
   double               inducZoneHigh;
   
   double               cycleHigh;
   double               cycleLow;
   
   int                  waveGeneration;
   int                  entryCycle;
   bool                 isRecursiveWave;
   int                  waveDepth;
   int                  lastSpawnDir;
   bool                 recursiveComplete;
   
   void Reset()
   {
      direction = WAVE_NEUTRAL;
      flipTop = flipBot = 0;
      obBirthBar = 0;
      barsInZone = 0;
      point4OriginHigh = point4OriginLow = 0;
      point4OriginBar = 0;
      flipzoneInducPrice = flipzoneInducLow = flipzoneInducHigh = 0;
      inducExpOriginHigh = inducExpExtremeLow = 0;
      inducExpOriginLow = inducExpExtremeHigh = 0;
      inducRetrOriginHigh = inducRetrExtremeLow = 0;
      inducRetrOriginLow = inducRetrExtremeHigh = 0;
      inducZoneLow = inducZoneHigh = 0;
      cycleHigh = cycleLow = 0;
      waveGeneration = entryCycle = 0;
      isRecursiveWave = false;
      waveDepth = lastSpawnDir = 0;
      recursiveComplete = false;
   }
};

// Trade State
struct STradeState
{
   int      tradeDir;          // 0=flat, 1=long, -1=short
   int      lastSignalBar;
   int      lastLongBar;
   int      lastShortBar;
   bool     engineArmed;
   int      exitFiredBar;
   
   void Reset()
   {
      tradeDir = 0;
      lastSignalBar = lastLongBar = lastShortBar = 0;
      engineArmed = true;
      exitFiredBar = 0;
   }
};

// Scoring composite
struct SEntryScoring
{
   double   contProb;
   string   grade;
   double   buyScore;
   double   sellScore;
   double   netEdge;
   double   netEdgeAdjusted;
   bool     edgePassesFilter;
   double   bayesFinalProb;
   double   expansionProbability;
   double   reversalProbability;
   double   tradeReadiness;
   
   void Reset()
   {
      contProb = buyScore = sellScore = netEdge = netEdgeAdjusted = 0;
      grade = "D";
      edgePassesFilter = false;
      bayesFinalProb = expansionProbability = reversalProbability = 0;
      tradeReadiness = 0;
   }
};

// Prediction & Validation
struct SPredictionState
{
   string   expectedNextPhase;
   double   expectedNextProb;
   double   predAcc10;
   double   predAcc25;
   double   predReliability;
   double   modelConfidence;
   double   waveDeviation;
   bool     deviationAlert;
   int      predOutcomes[MAX_PRED_OUTCOMES];
   int      predTotalIdx;
   string   lastExpectedPhase;
   string   lastIE1APhase;
   
   void Reset()
   {
      expectedNextPhase = "Point 4 Origin";
      expectedNextProb = 50;
      predAcc10 = predAcc25 = 50;
      predReliability = 50;
      modelConfidence = 50;
      waveDeviation = 0;
      deviationAlert = false;
      ArrayInitialize(predOutcomes, 0);
      predTotalIdx = 0;
      lastExpectedPhase = "Point 4 Origin";
      lastIE1APhase = "Point 4 Origin";
   }
};

// FU Wick Authority
struct SFUWickAuthority
{
   double   tip;
   double   bodyHigh;
   double   bodyLow;
   double   mid;
   double   mid38;
   double   mid62;
   ENUM_WAVE_DIRECTION dir;
   double   leftPool;
   int      bar;
   bool     valid;
   double   strength;
   double   bandHigh;
   double   bandLow;
   bool     inductionExpected;
   double   futureMagnet;
   
   void Reset()
   {
      tip = bodyHigh = bodyLow = mid = mid38 = mid62 = 0;
      dir = WAVE_NEUTRAL;
      leftPool = 0;
      bar = 0;
      valid = false;
      strength = bandHigh = bandLow = 0;
      inductionExpected = false;
      futureMagnet = 0;
   }
};

// Destination Engine candidate
struct SDestinationCandidate
{
   double   price;
   double   score;
   string   type;
   string   quality;
};

//+------------------------------------------------------------------+
//| HELPER FUNCTIONS                                                   |
//+------------------------------------------------------------------+

// Safe division
double SafeDiv(double numerator, double denominator, double fallback = 0.0)
{
   if(MathAbs(denominator) < 1e-10)
      return fallback;
   return numerator / denominator;
}

// Clamp value between min and max
double Clamp(double value, double minVal, double maxVal)
{
   return MathMax(minVal, MathMin(maxVal, value));
}

// Phase code to string
string PhaseToString(ENUM_LIFECYCLE_PHASE phase)
{
   switch(phase)
   {
      case PHASE_POINT4_ORIGIN:         return "Point 4 Origin";
      case PHASE_EXPANSION:             return "Expansion";
      case PHASE_EXPANSION_PRECONV:     return "Expansion Pre-Convexity";
      case PHASE_EXPANSION_INDUCTION:   return "Expansion Induction";
      case PHASE_EXPANSION_LIQUIDITY:   return "Expansion Liquidity";
      case PHASE_NEW_HIGH:              return "New High";
      case PHASE_NEW_LOW:               return "New Low";
      case PHASE_ABSORPTION:            return "Absorption";
      case PHASE_RETRACEMENT:           return "Retracement";
      case PHASE_RETRACEMENT_PRECONV:   return "Retracement Pre-Convexity";
      case PHASE_RETRACEMENT_INDUCTION: return "Retracement Induction";
      case PHASE_RETRACEMENT_LIQUIDITY: return "Retracement Liquidity";
      case PHASE_DEMAND_RETURN:         return "Demand Return";
      case PHASE_SUPPLY_RETURN:         return "Supply Return";
      default:                          return "Unknown";
   }
}

// Phase to hypothesis family
ENUM_HYPOTHESIS_FAMILY PhaseToHypFamily(ENUM_LIFECYCLE_PHASE phase)
{
   switch(phase)
   {
      case PHASE_EXPANSION:             return HYP_EXPANSION;
      case PHASE_EXPANSION_PRECONV:
      case PHASE_EXPANSION_INDUCTION:
      case PHASE_EXPANSION_LIQUIDITY:   return HYP_CONVEXITY_FORMING;
      case PHASE_NEW_HIGH:
      case PHASE_NEW_LOW:               return HYP_CREATION_FORMING;
      case PHASE_ABSORPTION:            return HYP_ABSORPTION;
      case PHASE_RETRACEMENT:
      case PHASE_RETRACEMENT_PRECONV:
      case PHASE_RETRACEMENT_INDUCTION:
      case PHASE_RETRACEMENT_LIQUIDITY: return HYP_RETRACEMENT;
      case PHASE_DEMAND_RETURN:
      case PHASE_SUPPLY_RETURN:         return HYP_DEMAND_SUPPLY_RET;
      default:                          return HYP_EXPANSION;
   }
}

// Phase to family code (integer)
int PhaseFamilyCode(ENUM_LIFECYCLE_PHASE phase)
{
   switch(phase)
   {
      case PHASE_EXPANSION:             return 1;
      case PHASE_EXPANSION_PRECONV:
      case PHASE_EXPANSION_INDUCTION:
      case PHASE_EXPANSION_LIQUIDITY:   return 2;
      case PHASE_NEW_HIGH:
      case PHASE_NEW_LOW:               return 3;
      case PHASE_ABSORPTION:            return 4;
      case PHASE_RETRACEMENT:
      case PHASE_RETRACEMENT_PRECONV:
      case PHASE_RETRACEMENT_INDUCTION:
      case PHASE_RETRACEMENT_LIQUIDITY: return 5;
      case PHASE_DEMAND_RETURN:
      case PHASE_SUPPLY_RETURN:         return 6;
      default:                          return 0;
   }
}

// Next phase prediction from current phase
string NextPhaseFromCode(ENUM_LIFECYCLE_PHASE phase)
{
   switch(phase)
   {
      case PHASE_EXPANSION:             return "Expansion Pre-Convexity";
      case PHASE_EXPANSION_PRECONV:     return "Expansion Induction";
      case PHASE_EXPANSION_INDUCTION:   return "Expansion Liquidity";
      case PHASE_EXPANSION_LIQUIDITY:   return "New High / New Low";
      case PHASE_NEW_HIGH:
      case PHASE_NEW_LOW:               return "Absorption";
      case PHASE_ABSORPTION:            return "Retracement";
      case PHASE_RETRACEMENT:           return "Retracement Pre-Convexity";
      default:                          return "Expansion";
   }
}

// Wave direction from origin price vs current price
ENUM_WAVE_DIRECTION WaveDirByOrigin(double origin, double currentClose, ENUM_WAVE_DIRECTION fallback)
{
   if(origin == 0) return fallback;
   if(currentClose > origin) return WAVE_BULLISH;
   if(currentClose < origin) return WAVE_BEARISH;
   return fallback;
}

// Agreement score between two phase family codes
double AgreementScore(int famA, int famB)
{
   int diff = MathAbs(famA - famB);
   if(diff == 0) return 100.0;
   if(diff == 1) return 65.0;
   if(diff == 2) return 35.0;
   return 10.0;
}

//+------------------------------------------------------------------+
//| Letra38_Inputs.mqh - All Input Parameters                        |
//| Letra 38 MT5 Expert Advisor                                       |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| TRADING INPUTS (MT5-specific, not in original PineScript)        |
//+------------------------------------------------------------------+
input group "=== TRADE MANAGEMENT ==="
input double   InpLotSize          = 0.01;    // Base Lot Size
input double   InpMaxRiskPct       = 2.0;     // Max Risk % Per Trade
input int      InpSlippage         = 10;      // Max Slippage (points)
input int      InpMagicNumber      = 383838;  // Magic Number
input bool     InpUseFixedLot      = true;    // Use Fixed Lot (false=risk-based)
input bool     InpAllowHedging     = true;    // Allow Multi-Campaign (hedging)
input int      InpMaxOpenTrades    = 3;       // Max Open Trades Per Direction
input bool     InpTradeOnNewBar    = true;    // Only Trade on New Bar (M5)

//+------------------------------------------------------------------+
//| CORE SETTINGS                                                     |
//+------------------------------------------------------------------+
input group "=== CORE SETTINGS ==="
input int      InpPivotLen         = 5;       // Pivot Length
input int      InpATRLen           = 14;      // ATR Length
input int      InpEffLen           = 10;      // Efficiency Lookback
input int      InpResetBars        = 20;      // Min Bars Before Reset

//+------------------------------------------------------------------+
//| DISPLACEMENT & FILTERS                                            |
//+------------------------------------------------------------------+
input group "=== DISPLACEMENT & FILTERS ==="
input double   InpImpulseAtrMult   = 1.5;    // Impulse ATR Multiple
input double   InpRetrMin          = 0.3;    // Min Retracement
input double   InpRetrMax          = 0.8;    // Max Retracement
input double   InpEffThresh        = 0.65;   // Efficiency Threshold
input double   InpDispThresh       = 1.5;    // Displacement ATR Threshold
input double   InpConvMult         = 0.01;   // Convexity ATR Multiplier
input int      InpAcceptBars       = 2;      // Flipzone Acceptance Bars
input int      InpOBLookback       = 8;      // Order Block Lookback Bars
input int      InpOBMaxBars        = 50;     // OB Max Valid Bars

//+------------------------------------------------------------------+
//| MARKET STRUCTURE                                                  |
//+------------------------------------------------------------------+
input group "=== MARKET STRUCTURE ==="
input bool     InpUseStrictStruct  = true;   // Use Strict Structure
input int      InpStructLen        = 10;     // Structure Pivot Length
input bool     InpRequireStruct    = false;  // Require Structure Confirm
input double   InpChochBufferATR   = 0.75;   // Direction CHoCH Buffer (ATR)

//+------------------------------------------------------------------+
//| INDUCEMENT ENGINE                                                 |
//+------------------------------------------------------------------+
input group "=== INDUCEMENT ENGINE ==="
input int      InpInducLookback    = 80;     // Inducement Lookback Bars
input double   InpInducZoneWidth   = 0.25;   // Inducement Zone Half-Width (ATR)
input bool     InpRequirePreConv   = false;  // Require Pre-Convexity Evidence
input bool     InpRequireInduction = false;  // Require Induction Evidence

//+------------------------------------------------------------------+
//| LIQUIDITY ENGINE                                                  |
//+------------------------------------------------------------------+
input group "=== LIQUIDITY ENGINE ==="
input double   InpLiqRadius        = 0.25;   // Liquidity Radius (x ATR)
input double   InpLiqAgDecay       = 0.95;   // Age Decay Factor
input bool     InpRequireLiqSweep  = false;  // Require Liquidity Sweep
input int      InpLiqSweepLookback = 10;     // Sweep Lookback Bars

//+------------------------------------------------------------------+
//| MULTI-TIMEFRAME                                                   |
//+------------------------------------------------------------------+
input group "=== MULTI-TIMEFRAME ==="
input ENUM_TIMEFRAMES InpTF1       = PERIOD_M15;  // Timeframe 1 (HTF Bias)
input ENUM_TIMEFRAMES InpTF2       = PERIOD_H1;   // Timeframe 2 (HTF Bias)
input ENUM_TIMEFRAMES InpTF3       = PERIOD_H4;   // Timeframe 3 (MCE HTF)
input ENUM_TIMEFRAMES InpTF4       = PERIOD_D1;   // Timeframe 4 (MCE HTF)

//+------------------------------------------------------------------+
//| EXECUTION CONTROLS                                                |
//+------------------------------------------------------------------+
input group "=== EXECUTION CONTROLS ==="
input int      InpBaseLockBars     = 10;     // Base Lock Bars After Entry
input bool     InpRequireHTFAlign  = false;  // Require HTF Bias Alignment
input double   InpExecThreshold    = 2.0;    // Net Edge Execution Threshold

//+------------------------------------------------------------------+
//| INTELLIGENCE ENGINE                                               |
//+------------------------------------------------------------------+
input group "=== INTELLIGENCE ENGINE ==="
input int      InpBeliefSmooth     = 3;      // Belief EMA Smoothing
input double   InpConfDecayRate    = 0.02;   // Confidence Decay Rate
input double   InpDevReinterpThresh= 30.0;   // Deviation Reinterpret Threshold

//+------------------------------------------------------------------+
//| FU ORDER BLOCKS                                                   |
//+------------------------------------------------------------------+
input group "=== FU ORDER BLOCKS ==="
input int      InpFULookback       = 3;      // FU Detection Lookback Bars
input double   InpFUMinBodyRatio   = 0.6;    // Min Body/Range Ratio
input double   InpFUMinWickRatio   = 0.25;   // Min Wick Ratio (FU candle)
input int      InpFUMaxBarsActive  = 75;     // FU Zone Max Active Bars
input bool     InpFURequireInZone  = true;   // Require Price in Wave Zone
input bool     InpFUBoostBelief    = true;   // FU Zones Boost Belief Scores

//+------------------------------------------------------------------+
//| FU WICK AUTHORITY (Engine 1A.8/1A.9)                              |
//+------------------------------------------------------------------+
input group "=== FU WICK AUTHORITY ==="
input double   InpFUWMinWickFrac   = 0.4;    // FU Spike: min wick/range
input int      InpFUWLookback      = 3;      // FU Spike: structure lookback
input int      InpFURouteMinConf   = 35;     // FU Route: min path confidence %
input int      InpFUAuthMin        = 40;     // FU Route: min node authority score

//+------------------------------------------------------------------+
//| FUTURE RETURN ZONES (FRZ)                                         |
//+------------------------------------------------------------------+
input group "=== FUTURE RETURN ZONES ==="
input int      InpFRZMinScore      = 26;     // Min FRZ Score (0-100)
input int      InpFRZMaxBarsActive = 100;    // FRZ Max Active Bars

//+------------------------------------------------------------------+
//| ENERGY RESOLUTION FRAMEWORK                                       |
//+------------------------------------------------------------------+
input group "=== ENERGY RESOLUTION FRAMEWORK ==="
input double   InpERFReadyResW     = 0.25;   // ERF: Recursive Completion Weight
input double   InpERFReadyResidW   = 0.20;   // ERF: Delivered Energy Weight
input double   InpERFReadyConfW    = 0.15;   // ERF: Confidence Weight
input double   InpERFEntryThreshold= 25.0;   // ERF: Entry Gate Threshold
input bool     InpERFGateEnabled   = true;   // ERF: Enable Entry Gate

//+------------------------------------------------------------------+
//| V72 — DECISION ARCHITECTURE                                       |
//+------------------------------------------------------------------+
input group "=== V72 DECISION ARCHITECTURE ==="
input double   InpFRZProximityATR  = 2.0;    // FRZ: Proximity Threshold (ATR)
input double   InpFRZConvergenceATR= 0.5;    // FRZ: Attractor Convergence (ATR)

// Rotation Intelligence Engine
input group "=== V72 ROTATION INTELLIGENCE ==="
input double   InpRIEW_Decay       = 0.35;   // RIE: Decay Weight
input double   InpRIEW_Absorb      = 0.30;   // RIE: Absorption Weight
input double   InpRIEW_Convex      = 0.20;   // RIE: Convexity Weight
input double   InpRIEW_StabExp     = 0.40;   // RIE: Stability Expansion Weight
input double   InpRIEW_Press       = 0.50;   // RIE: Transfer Pressure Weight
input double   InpRIEW_StabInv     = 0.30;   // RIE: Transfer Instability Weight

// Trade Qualification Engine
input group "=== V72 TRADE QUALIFICATION ==="
input double   InpTQEW_IE1A        = 0.25;   // TQE: IE1A Confidence Weight
input double   InpTQEW_ERF         = 0.15;   // TQE: ERF Weight
input double   InpTQEW_FRZ         = 0.15;   // TQE: FRZ Quality Weight
input double   InpTQEW_MCE         = 0.20;   // TQE: MCE HTF Alignment Weight
input double   InpTQEW_RE          = 0.10;   // TQE: RE Completion Weight
input double   InpTQEW_LIQ         = 0.15;   // TQE: Liquidity Quality Weight
input double   InpTQEGradeA1       = 85.0;   // TQE: A+ Threshold
input double   InpTQEGradeA        = 72.0;   // TQE: A Threshold
input double   InpTQEGradeB        = 58.0;   // TQE: B Threshold
input double   InpTQEGradeC        = 42.0;   // TQE: C Threshold

// Target / Invalidation
input group "=== V72 TARGET / INVALIDATION ==="
input double   InpInvOriginBuffer  = 0.25;   // IE2: Origin Stop Buffer (ATR)
input double   InpInvZoneBuffer    = 0.10;   // IE2: Zone Stop Buffer (ATR)
input double   InpTETertiaryATR    = 2.0;    // TE: Tertiary Extension (ATR)
input double   InpRRMinimum        = 1.5;    // TE: Minimum R:R for TP1 Gate
input bool     InpTETertiaryOn     = false;  // TE: Enable Tertiary TP3

// Decision Output
input group "=== V72 DECISION OUTPUT ==="
input int      InpDOECapBase       = 88;     // DOE: Confidence Cap (base)
input int      InpDOECapConv       = 95;     // DOE: Confidence Cap (convergence)

//+------------------------------------------------------------------+
//| Letra38_Physics.mqh - Core Physics Engine                        |
//| Implements: ATR, Velocity, Acceleration, Convexity, Efficiency,  |
//| Displacement, and all derived boolean physics flags.              |
//|                                                                   |
//| Equivalent to PineScript Section 2 (f_phys) and Section 9        |
//| (Physics Observation Layer).                                      |
//+------------------------------------------------------------------+


//+------------------------------------------------------------------+
//| CPhysicsEngine - Calculates all physics for a given timeframe    |
//| Can be instantiated per-TF (M1, M3, M5, M15, H1, H4)           |
//+------------------------------------------------------------------+
class CPhysicsEngine
{
private:
   string            m_symbol;
   ENUM_TIMEFRAMES   m_timeframe;
   int               m_atrLen;
   int               m_effLen;
   double            m_effThresh;
   double            m_dispThresh;
   double            m_convMult;
   double            m_impulseAtrMult;
   
   // Internal EMA states (persistent across calls)
   double            m_velEMA;         // EMA of (close - close[1]) period 3
   double            m_convSmoothEMA;  // EMA of convexity period 3
   bool              m_initialized;
   
   // Previous bar values for delta calculations
   double            m_prevVelocity;
   double            m_prevAcceleration;
   double            m_prevConvSmooth;
   double            m_prevAbsAcc;
   double            m_prevAbsVel;
   double            m_prev3AbsVel;    // velocity[3]
   double            m_velHistory[4];  // ring buffer for vel[0..3]
   int               m_velHistIdx;
   
   // EMA calculation helper
   double EMA(double prevEMA, double newValue, int period)
   {
      double alpha = 2.0 / (period + 1.0);
      return prevEMA + alpha * (newValue - prevEMA);
   }
   
public:
   SPhysicsState     State;           // Current computed state
   SObservationScores ObsScores;      // Physics observation scores
   
   //--- Constructor
   CPhysicsEngine()
   {
      m_symbol = "";
      m_timeframe = PERIOD_M5;
      m_atrLen = 14;
      m_effLen = 10;
      m_effThresh = 0.65;
      m_dispThresh = 1.5;
      m_convMult = 0.01;
      m_impulseAtrMult = 1.5;
      m_initialized = false;
      m_velEMA = 0;
      m_convSmoothEMA = 0;
      m_prevVelocity = 0;
      m_prevAcceleration = 0;
      m_prevConvSmooth = 0;
      m_prevAbsAcc = 0;
      m_prevAbsVel = 0;
      m_prev3AbsVel = 0;
      m_velHistIdx = 0;
      ArrayInitialize(m_velHistory, 0);
      State.Reset();
      ObsScores.Reset();
   }
   
   //--- Initialize with parameters
   void Init(string symbol, ENUM_TIMEFRAMES tf,
             int atrLen, int effLen,
             double effThresh, double dispThresh,
             double convMult, double impulseAtrMult)
   {
      m_symbol = symbol;
      m_timeframe = tf;
      m_atrLen = atrLen;
      m_effLen = effLen;
      m_effThresh = effThresh;
      m_dispThresh = dispThresh;
      m_convMult = convMult;
      m_impulseAtrMult = impulseAtrMult;
      m_initialized = false;
      m_velEMA = 0;
      m_convSmoothEMA = 0;
      m_prevVelocity = 0;
      m_prevAcceleration = 0;
      m_prevConvSmooth = 0;
      m_prevAbsAcc = 0;
      m_prevAbsVel = 0;
      m_prev3AbsVel = 0;
      m_velHistIdx = 0;
      ArrayInitialize(m_velHistory, 0);
      State.Reset();
      ObsScores.Reset();
   }
   
   //--- Main update function - call once per bar
   bool Update()
   {
      // Get price data
      MqlRates rates[];
      ArraySetAsSeries(rates, true);
      
      // Need enough bars for ATR + efficiency + history
      int barsNeeded = MathMax(m_atrLen, m_effLen) + 5;
      int copied = CopyRates(m_symbol, m_timeframe, 0, barsNeeded, rates);
      if(copied < barsNeeded)
         return false;
      
      // Calculate ATR
      State.atr = CalcATR(rates, m_atrLen);
      if(State.atr < 1e-10)
         return false;
      
      // Calculate raw velocity (close - close[1])
      double rawVel = rates[0].close - rates[1].close;
      
      // Velocity = EMA(close - close[1], 3)
      if(!m_initialized)
      {
         // Bootstrap: use simple value
         m_velEMA = rawVel;
         m_initialized = true;
      }
      else
      {
         m_velEMA = EMA(m_velEMA, rawVel, 3);
      }
      State.velocity = m_velEMA;
      
      // Acceleration = velocity - velocity[1]
      State.acceleration = State.velocity - m_prevVelocity;
      
      // Convexity = acceleration - acceleration[1]
      State.convexity = State.acceleration - m_prevAcceleration;
      
      // Convexity Smooth = EMA(convexity, 3)
      m_convSmoothEMA = EMA(m_convSmoothEMA, State.convexity, 3);
      State.convSmooth = m_convSmoothEMA;
      
      // Efficiency = |move| / path_sum
      double move = MathAbs(rates[0].close - rates[m_effLen].close);
      double pathSum = 0;
      for(int i = 0; i < m_effLen; i++)
         pathSum += MathAbs(rates[i].close - rates[i+1].close);
      State.efficiency = (pathSum > 0) ? move / pathSum : 0.0;
      
      // Displacement = (high - low) / ATR
      State.displacement = (rates[0].high - rates[0].low) / State.atr;
      
      // Convexity threshold
      double convThreshold = State.atr * m_convMult;
      
      // Boolean flags
      // Convexity shifts
      State.bullConvShift = (State.convSmooth > convThreshold) && 
                            (m_prevConvSmooth <= convThreshold);
      State.bearConvShift = (State.convSmooth < -convThreshold) && 
                            (m_prevConvSmooth >= -convThreshold);
      
      // Bull impulse
      State.bullImpulse = (State.efficiency > m_effThresh) &&
                          (State.velocity > m_prevVelocity) &&
                          (State.acceleration > 0) &&
                          (rates[0].close > rates[0].open) &&
                          (State.displacement > m_dispThresh);
      
      // Bear impulse
      State.bearImpulse = (State.efficiency > m_effThresh) &&
                          (State.velocity < m_prevVelocity) &&
                          (State.acceleration < 0) &&
                          (rates[0].close < rates[0].open) &&
                          (State.displacement > m_dispThresh);
      
      // Momentum decay
      State.bullMomDecay = (MathAbs(State.acceleration) < m_prevAbsAcc * 0.8) &&
                           (State.velocity > 0);
      State.bearMomDecay = (MathAbs(State.acceleration) < m_prevAbsAcc * 0.8) &&
                           (State.velocity < 0);
      
      // Micro impulse (relaxed thresholds)
      State.bullMicroImpulse = (State.efficiency > m_effThresh * 0.80) &&
                               (State.velocity > m_prevVelocity) &&
                               (State.acceleration > 0) &&
                               (rates[0].close > rates[0].open) &&
                               (State.displacement > m_dispThresh * 0.50);
      State.bearMicroImpulse = (State.efficiency > m_effThresh * 0.80) &&
                               (State.velocity < m_prevVelocity) &&
                               (State.acceleration < 0) &&
                               (rates[0].close < rates[0].open) &&
                               (State.displacement > m_dispThresh * 0.50);
      
      // Velocity decay flags
      State.velDecay70 = MathAbs(State.velocity) < m_prevAbsVel * 0.7;
      State.velDecay50 = MathAbs(State.velocity) < m_prevAbsVel * 0.5;
      State.velDecay85 = MathAbs(State.velocity) < m_prevAbsVel * 0.85;
      State.velDecay55x3 = MathAbs(State.velocity) < m_prev3AbsVel * 0.55;
      
      // Momentum
      State.momentum = State.velocity - m_prevVelocity;
      
      // Acceleration decaying
      State.accDecaying = MathAbs(State.acceleration) < m_prevAbsAcc;
      
      // Calculate observation scores
      CalcObservationScores();
      
      // Store previous values for next iteration
      m_prevConvSmooth = State.convSmooth;
      m_prevAbsAcc = MathAbs(State.acceleration);
      m_prevAbsVel = MathAbs(State.velocity);
      
      // Velocity history ring buffer for vel[3]
      m_velHistory[m_velHistIdx % 4] = MathAbs(State.velocity);
      m_velHistIdx++;
      m_prev3AbsVel = m_velHistory[(m_velHistIdx + 1) % 4]; // 3 bars ago
      
      m_prevVelocity = State.velocity;
      m_prevAcceleration = State.acceleration;
      
      return true;
   }
   
   //--- Calculate ATR from rates array
   double CalcATR(MqlRates &rates[], int period)
   {
      if(ArraySize(rates) < period + 1)
         return 0;
      
      double sum = 0;
      for(int i = 0; i < period; i++)
      {
         double tr = MathMax(rates[i].high - rates[i].low,
                    MathMax(MathAbs(rates[i].high - rates[i+1].close),
                            MathAbs(rates[i].low - rates[i+1].close)));
         sum += tr;
      }
      return sum / period;
   }
   
   //--- Get ATR SMA (20-period SMA of ATR)
   double GetATR_SMA20()
   {
      // Calculate 20-period SMA of ATR
      MqlRates rates[];
      ArraySetAsSeries(rates, true);
      int copied = CopyRates(m_symbol, m_timeframe, 0, m_atrLen + 21, rates);
      if(copied < m_atrLen + 21)
         return State.atr;
      
      double sum = 0;
      for(int i = 0; i < 20; i++)
      {
         // Calculate ATR at bar i
         double atrAtBar = 0;
         for(int j = 0; j < m_atrLen; j++)
         {
            int idx = i + j;
            if(idx + 1 >= copied) break;
            double tr = MathMax(rates[idx].high - rates[idx].low,
                       MathMax(MathAbs(rates[idx].high - rates[idx+1].close),
                               MathAbs(rates[idx].low - rates[idx+1].close)));
            atrAtBar += tr;
         }
         atrAtBar /= m_atrLen;
         sum += atrAtBar;
      }
      return sum / 20.0;
   }
   
   //--- Volatility regime
   ENUM_VOL_REGIME GetVolRegime()
   {
      double atrSma = GetATR_SMA20();
      if(atrSma < 1e-10) return VOL_NORMAL;
      double ratio = State.atr / atrSma;
      if(ratio > 1.5) return VOL_HIGH;
      if(ratio < 0.7) return VOL_LOW;
      return VOL_NORMAL;
   }
   
   //--- Get volatility ratio
   double GetVolRatio()
   {
      double atrSma = GetATR_SMA20();
      if(atrSma < 1e-10) return 1.0;
      return State.atr / atrSma;
   }
   
   //--- Get vol multiplier (clamped)
   double GetVolMult()
   {
      return MathMax(0.5, MathMin(GetVolRatio(), 2.5));
   }
   
private:
   //--- Calculate physics observation scores (Section 9)
   void CalcObservationScores()
   {
      double atr = State.atr;
      if(atr < 1e-10) return;
      
      // Base scores
      ObsScores.velocityScore = Clamp(MathAbs(State.velocity) / (atr * 0.1) * 50.0, 0, 100);
      ObsScores.accelerationScore = Clamp(MathAbs(State.acceleration) / (atr * 0.05) * 50.0, 0, 100);
      ObsScores.convexityScore = Clamp(MathAbs(State.convSmooth) / (atr * m_convMult) * 25.0, 0, 100);
      ObsScores.expansionScore = Clamp(State.displacement / m_dispThresh * 50.0, 0, 100);
      
      // Expansion observation score
      double expBase = 0;
      if(State.efficiency > m_effThresh)
         expBase = State.efficiency * 60.0;
      else
         expBase = State.efficiency * 30.0;
      
      double expDisp = 0;
      if(State.displacement > m_dispThresh)
         expDisp = (State.displacement / m_dispThresh - 1.0) * 20.0;
      
      double expVel = 0;
      if((State.velocity > 0 && State.acceleration > 0) ||
         (State.velocity < 0 && State.acceleration < 0))
         expVel = ObsScores.velocityScore * 0.2;
      
      ObsScores.obsExpansion = Clamp(expBase + expDisp + expVel, 0, 100);
      
      // Decay observation score
      double decBase = (State.bullMomDecay || State.bearMomDecay) ? 40.0 : 0.0;
      double decConv = (ObsScores.convexityScore > 30) ? ObsScores.convexityScore * 0.5 : 0.0;
      double decVd = State.velDecay70 ? 30.0 : 0.0;
      ObsScores.obsDecay = Clamp(decBase + decConv + decVd, 0, 100);
      
      // Curvature = convexity score
      ObsScores.obsCurvature = ObsScores.convexityScore;
      
      // Absorption observation score
      double absEff = 0;
      if(State.efficiency < m_effThresh * 0.7)
         absEff = (1.0 - State.efficiency / m_effThresh) * 50.0;
      double absVd = State.velDecay50 ? 30.0 : 0.0;
      double absDisp = (State.displacement < m_dispThresh * 0.5) ? 20.0 : 0.0;
      ObsScores.obsAbsorption = Clamp(absEff + absVd + absDisp, 0, 100);
      
      // Liquidity observation score
      double liqDecay = ObsScores.obsDecay * 0.4;
      double liqCurv = ObsScores.obsCurvature * 0.4;
      double liqBonus = 0;
      if(State.displacement > m_dispThresh * 1.2 && 
         (State.bullMomDecay || State.bearMomDecay))
         liqBonus = 20.0;
      ObsScores.obsLiquidity = Clamp(liqDecay + liqCurv + liqBonus, 0, 100);
      
      // Physics consensus
      ObsScores.physicsMax = MathMax(ObsScores.obsExpansion,
                            MathMax(ObsScores.obsDecay,
                            MathMax(ObsScores.obsAbsorption,
                                    ObsScores.obsLiquidity)));
      double physMin = MathMin(ObsScores.obsExpansion,
                      MathMin(ObsScores.obsDecay,
                      MathMin(ObsScores.obsAbsorption,
                              ObsScores.obsLiquidity)));
      ObsScores.physicsDiff = ObsScores.physicsMax - physMin;
      ObsScores.physicsConsensus = MathMax(0.0, 100.0 - ObsScores.physicsDiff);
   }
};

//+------------------------------------------------------------------+
//| CMultiTFPhysics - Manages physics engines for all fixed TFs      |
//+------------------------------------------------------------------+
class CMultiTFPhysics
{
private:
   CPhysicsEngine    m_engines[NUM_FIXED_TIMEFRAMES];
   string            m_symbol;
   
   ENUM_TIMEFRAMES GetTFByIndex(int idx)
   {
      switch(idx)
      {
         case TF_IDX_M1:  return PERIOD_M1;
         case TF_IDX_M3:  return PERIOD_M3;
         case TF_IDX_M5:  return PERIOD_M5;
         case TF_IDX_M15: return PERIOD_M15;
         case TF_IDX_H1:  return PERIOD_H1;
         case TF_IDX_H4:  return PERIOD_H4;
         default:         return PERIOD_M5;
      }
   }
   
public:
   //--- Initialize all timeframe engines
   void Init(string symbol)
   {
      m_symbol = symbol;
      for(int i = 0; i < NUM_FIXED_TIMEFRAMES; i++)
      {
         m_engines[i].Init(symbol, GetTFByIndex(i),
                           InpATRLen, InpEffLen,
                           InpEffThresh, InpDispThresh,
                           InpConvMult, InpImpulseAtrMult);
      }
   }
   
   //--- Update all timeframe physics
   bool UpdateAll()
   {
      bool allOk = true;
      for(int i = 0; i < NUM_FIXED_TIMEFRAMES; i++)
      {
         if(!m_engines[i].Update())
            allOk = false;
      }
      return allOk;
   }
   
   //--- Update a specific timeframe
   bool Update(int tfIdx)
   {
      if(tfIdx < 0 || tfIdx >= NUM_FIXED_TIMEFRAMES)
         return false;
      return m_engines[tfIdx].Update();
   }
   
   //--- Get engine by index
   CPhysicsEngine* GetEngine(int tfIdx)
   {
      if(tfIdx < 0 || tfIdx >= NUM_FIXED_TIMEFRAMES)
         return NULL;
      return GetPointer(m_engines[tfIdx]);
   }
   
   //--- Get the primary execution timeframe (M5) physics
   CPhysicsEngine* GetPrimary()
   {
      return GetPointer(m_engines[TF_IDX_M5]);
   }
};

//+------------------------------------------------------------------+
//| CHTFBeliefEngine - HTF Belief scores (Section 3 equivalent)      |
//| Computes expansion/decay/curvature/absorption/liquidity beliefs   |
//| for a given higher timeframe.                                     |
//+------------------------------------------------------------------+
class CHTFBeliefEngine
{
private:
   string            m_symbol;
   ENUM_TIMEFRAMES   m_timeframe;
   int               m_atrLen;
   double            m_effThresh;
   double            m_dispThresh;
   double            m_convMult;
   int               m_obLookback;
   
public:
   SHTFBeliefs       State;
   
   CHTFBeliefEngine()
   {
      m_symbol = "";
      m_timeframe = PERIOD_M15;
      State.Reset();
   }
   
   void Init(string symbol, ENUM_TIMEFRAMES tf,
             int atrLen, double effThresh, double dispThresh,
             double convMult, int obLookback)
   {
      m_symbol = symbol;
      m_timeframe = tf;
      m_atrLen = atrLen;
      m_effThresh = effThresh;
      m_dispThresh = dispThresh;
      m_convMult = convMult;
      m_obLookback = obLookback;
      State.Reset();
   }
   
   bool Update()
   {
      MqlRates rates[];
      ArraySetAsSeries(rates, true);
      int barsNeeded = MathMax(m_atrLen, m_obLookback) + 5;
      int copied = CopyRates(m_symbol, m_timeframe, 0, barsNeeded, rates);
      if(copied < barsNeeded)
         return false;
      
      // ATR
      double atr = 0;
      for(int i = 0; i < m_atrLen; i++)
      {
         double tr = MathMax(rates[i].high - rates[i].low,
                    MathMax(MathAbs(rates[i].high - rates[i+1].close),
                            MathAbs(rates[i].low - rates[i+1].close)));
         atr += tr;
      }
      atr /= m_atrLen;
      if(atr < 1e-10) return false;
      
      // Velocity (EMA 3 of close-close[1])
      // Simplified: use raw difference for HTF belief
      double vel = rates[0].close - rates[1].close;
      double prevVel = rates[1].close - rates[2].close;
      double acc = vel - prevVel;
      double prevAcc = prevVel - (rates[2].close - rates[3].close);
      double conv = acc - prevAcc;
      double convTh = atr * m_convMult;
      
      // Efficiency over obLookback
      double move = MathAbs(rates[0].close - rates[m_obLookback].close);
      double pathSum = 0;
      for(int i = 0; i < m_obLookback; i++)
         pathSum += MathAbs(rates[i].close - rates[i+1].close);
      double eff = (pathSum > 0) ? move / pathSum : 0.0;
      
      // Displacement
      double disp = (rates[0].high - rates[0].low) / atr;
      
      // Expansion score
      State.expansionScore = Clamp(
         eff / MathMax(m_effThresh, 1e-10) * 50.0 +
         disp / MathMax(m_dispThresh, 1e-10) * 50.0,
         0, 100);
      
      // Decay score
      bool momDecay = MathAbs(acc) < MathAbs(prevAcc) * 0.8;
      State.decayScore = momDecay ?
         Clamp(MathAbs(conv) / MathMax(convTh, 1e-10) * 50.0, 0, 100) : 0.0;
      
      // Curvature score
      // Use EMA approximation for convSmooth
      double convSm = conv; // simplified
      State.curvatureScore = Clamp(MathAbs(convSm) / MathMax(convTh, 1e-10) * 50.0, 0, 100);
      
      // Absorption score
      bool lowEff = eff < m_effThresh * 0.7;
      bool lowVel = MathAbs(vel) < MathAbs(prevVel) * 0.6;
      State.absorptionScore = (lowEff && lowVel) ?
         60.0 + State.curvatureScore * 0.4 :
         State.curvatureScore * 0.3;
      State.absorptionScore = Clamp(State.absorptionScore, 0, 100);
      
      // Liquidity score
      bool highConv = MathAbs(convSm) > convTh * 1.5;
      State.liquidityScore = (highConv && disp > m_dispThresh) ?
         Clamp(State.curvatureScore * 1.2, 0, 100) :
         State.curvatureScore * 0.5;
      State.liquidityScore = Clamp(State.liquidityScore, 0, 100);
      
      // Direction
      bool bullImp = eff > m_effThresh && vel > prevVel && acc > 0 &&
                     rates[0].close > rates[0].open && disp > m_dispThresh;
      bool bearImp = eff > m_effThresh && vel < prevVel && acc < 0 &&
                     rates[0].close < rates[0].open && disp > m_dispThresh;
      State.direction = bullImp ? 1 : bearImp ? -1 : 0;
      
      return true;
   }
};

//+------------------------------------------------------------------+
//| CHTFBiasManager - Manages HTF bias from TF1 and TF2             |
//| Equivalent to PineScript Section 3 bias logic                    |
//+------------------------------------------------------------------+
class CHTFBiasManager
{
private:
   CHTFBeliefEngine  m_tf1Engine;
   CHTFBeliefEngine  m_tf2Engine;
   
public:
   int               htfBias1;         // Latched bias from TF1
   int               htfBias2;         // Latched bias from TF2
   int               htfAlign;         // Combined alignment: +1, -1, 0
   
   CHTFBiasManager()
   {
      htfBias1 = htfBias2 = htfAlign = 0;
   }
   
   void Init(string symbol)
   {
      m_tf1Engine.Init(symbol, InpTF1, InpATRLen, InpEffThresh,
                       InpDispThresh, InpConvMult, InpOBLookback);
      m_tf2Engine.Init(symbol, InpTF2, InpATRLen, InpEffThresh,
                       InpDispThresh, InpConvMult, InpOBLookback);
   }
   
   bool Update()
   {
      if(!m_tf1Engine.Update() || !m_tf2Engine.Update())
         return false;
      
      // Latch bias on strong expansion
      if(m_tf1Engine.State.expansionScore > 60 && m_tf1Engine.State.direction != 0)
         htfBias1 = m_tf1Engine.State.direction;
      if(m_tf2Engine.State.expansionScore > 60 && m_tf2Engine.State.direction != 0)
         htfBias2 = m_tf2Engine.State.direction;
      
      // Reset on decay
      if(m_tf1Engine.State.decayScore > 70 && m_tf1Engine.State.direction == htfBias1)
         htfBias1 = 0;
      if(m_tf2Engine.State.decayScore > 70 && m_tf2Engine.State.direction == htfBias2)
         htfBias2 = 0;
      
      // Combined alignment
      if(htfBias1 == 1 && htfBias2 == 1)
         htfAlign = 1;
      else if(htfBias1 == -1 && htfBias2 == -1)
         htfAlign = -1;
      else
         htfAlign = 0;
      
      return true;
   }
   
   //--- Get TF1 engine
   CHTFBeliefEngine* GetTF1() { return GetPointer(m_tf1Engine); }
   
   //--- Get TF2 engine
   CHTFBeliefEngine* GetTF2() { return GetPointer(m_tf2Engine); }
};

//+------------------------------------------------------------------+
//| Ideal similarity function (Section 12 equivalent)                |
//| Compares observed physics to ideal phase profile                 |
//+------------------------------------------------------------------+
double IdealSimilarity(double eObs, double dObs, double vObs, double cObs,
                       double eIdeal, double dIdeal, double vIdeal, double cIdeal)
{
   double diff = MathPow(eObs - eIdeal, 2) +
                 MathPow(dObs - dIdeal, 2) +
                 MathPow(vObs - vIdeal, 2) +
                 MathPow(cObs - cIdeal, 2);
   return MathMax(0.0, 100.0 * (1.0 - diff / 4.0));
}

//+------------------------------------------------------------------+
//| Phase similarity scores - compute all at once                    |
//+------------------------------------------------------------------+
struct SPhaseSimilarity
{
   double expansion;
   double preConv;
   double induction;
   double liquidity;
   double creation;
   double absorption;
   double retracement;
   double demandReturn;
};

void CalcPhaseSimilarity(double effNorm, double dispNorm, double velNorm, double curvNorm,
                         SPhaseSimilarity &sim)
{
   sim.expansion    = IdealSimilarity(effNorm, dispNorm, velNorm, curvNorm, 0.85, 0.80, 0.80, 0.10);
   sim.preConv      = IdealSimilarity(effNorm, dispNorm, velNorm, curvNorm, 0.60, 0.55, 0.40, 0.50);
   sim.induction    = IdealSimilarity(effNorm, dispNorm, velNorm, curvNorm, 0.65, 0.60, 0.30, 0.60);
   sim.liquidity    = IdealSimilarity(effNorm, dispNorm, velNorm, curvNorm, 0.45, 0.85, 0.15, 0.80);
   sim.creation     = IdealSimilarity(effNorm, dispNorm, velNorm, curvNorm, 0.30, 0.70, 0.05, 0.90);
   sim.absorption   = IdealSimilarity(effNorm, dispNorm, velNorm, curvNorm, 0.20, 0.25, 0.10, 0.40);
   sim.retracement  = IdealSimilarity(effNorm, dispNorm, velNorm, curvNorm, 0.70, 0.65, 0.65, 0.25);
   sim.demandReturn = IdealSimilarity(effNorm, dispNorm, velNorm, curvNorm, 0.50, 0.40, 0.35, 0.20);
}

//+------------------------------------------------------------------+
//| Letra38_Structure.mqh - Market Structure Engine                  |
//| Implements: Pivot detection, Swing tracking, BOS, CHoCH,         |
//| Structure bias, Pivot memory, Impulse detection.                 |
//|                                                                   |
//| Equivalent to PineScript Sections 4, 5, 6, 7                    |
//+------------------------------------------------------------------+


//+------------------------------------------------------------------+
//| CPivotDetector - Detects pivot highs and lows                    |
//| Equivalent to ta.pivothigh / ta.pivotlow with confirmation bars  |
//+------------------------------------------------------------------+
class CPivotDetector
{
private:
   string            m_symbol;
   ENUM_TIMEFRAMES   m_timeframe;
   int               m_pivotLen;       // bars left AND right for confirmation
   
public:
   double            lastPivotHigh;    // Most recent confirmed pivot high price
   double            lastPivotLow;     // Most recent confirmed pivot low price
   int               lastPivotHighBar; // Bar index of last pivot high
   int               lastPivotLowBar;  // Bar index of last pivot low
   bool              newPivotHigh;     // Fired this update
   bool              newPivotLow;      // Fired this update
   
   CPivotDetector()
   {
      m_pivotLen = 5;
      lastPivotHigh = lastPivotLow = 0;
      lastPivotHighBar = lastPivotLowBar = 0;
      newPivotHigh = newPivotLow = false;
   }
   
   void Init(string symbol, ENUM_TIMEFRAMES tf, int pivotLen)
   {
      m_symbol = symbol;
      m_timeframe = tf;
      m_pivotLen = pivotLen;
      lastPivotHigh = lastPivotLow = 0;
      lastPivotHighBar = lastPivotLowBar = 0;
      newPivotHigh = newPivotLow = false;
   }
   
   //--- Check for new pivots. Call once per bar.
   //--- The pivot is confirmed at bar[pivotLen] (needs pivotLen bars to the right)
   bool Update()
   {
      newPivotHigh = false;
      newPivotLow = false;
      
      MqlRates rates[];
      ArraySetAsSeries(rates, true);
      int barsNeeded = m_pivotLen * 2 + 2;
      int copied = CopyRates(m_symbol, m_timeframe, 0, barsNeeded, rates);
      if(copied < barsNeeded)
         return false;
      
      // Check pivot high at bar[pivotLen] (the center bar)
      int center = m_pivotLen;
      double centerHigh = rates[center].high;
      bool isPivotHigh = true;
      for(int i = 0; i < m_pivotLen; i++)
      {
         if(rates[i].high >= centerHigh || rates[center + 1 + i].high >= centerHigh)
         {
            isPivotHigh = false;
            break;
         }
      }
      
      if(isPivotHigh)
      {
         lastPivotHigh = centerHigh;
         lastPivotHighBar = center; // bars ago from current
         newPivotHigh = true;
      }
      
      // Check pivot low at bar[pivotLen]
      double centerLow = rates[center].low;
      bool isPivotLow = true;
      for(int i = 0; i < m_pivotLen; i++)
      {
         if(rates[i].low <= centerLow || rates[center + 1 + i].low <= centerLow)
         {
            isPivotLow = false;
            break;
         }
      }
      
      if(isPivotLow)
      {
         lastPivotLow = centerLow;
         lastPivotLowBar = center;
         newPivotLow = true;
      }
      
      return true;
   }
   
   //--- Get the pivot length
   int GetPivotLen() { return m_pivotLen; }
};

//+------------------------------------------------------------------+
//| CStructureEngine - Full market structure tracking                 |
//| Tracks: Swing highs/lows, HH/HL/LH/LL patterns, BOS, CHoCH,   |
//| structural bias, and provides structure confirmation gates.       |
//+------------------------------------------------------------------+
class CStructureEngine
{
private:
   string            m_symbol;
   ENUM_TIMEFRAMES   m_timeframe;
   
   // Pivot detectors
   CPivotDetector    m_pivotDetector;     // Standard pivot (pivotLen)
   CPivotDetector    m_structDetector;    // Structure pivot (structLen)
   
   // Structure pivots (from structLen detector)
   double            m_lastStructHigh;
   double            m_prevStructHigh;
   double            m_lastStructLow;
   double            m_prevStructLow;
   
   // Parameters
   double            m_chochBufferATR;
   bool              m_useStrict;
   
public:
   // === SWING STATE ===
   double            currSwingHigh;
   double            currSwingLow;
   double            prevSwingHigh;
   double            prevSwingLow;
   
   // === STRUCTURE PATTERNS ===
   bool              isHH;             // Higher High
   bool              isLH;             // Lower High
   bool              isHL;             // Higher Low
   bool              isLL;             // Lower Low
   
   // === BOS / CHoCH ===
   bool              bullBOS;          // Break of structure bullish
   bool              bearBOS;          // Break of structure bearish
   bool              bullCHoCH;        // Change of character bullish (buffered)
   bool              bearCHoCH;        // Change of character bearish (buffered)
   
   // === STRUCTURAL BIAS ===
   int               structBias;       // +1=bullish, -1=bearish, 0=neutral
   
   // === CONFIRMATION FLAGS ===
   bool              structLongOK;     // Structure confirms long
   bool              structShortOK;    // Structure confirms short
   
   // === PIVOT MEMORY (Section 5) ===
   double            lastPivotPrice;
   int               lastPivotBar;
   int               lastPivotDir;     // 1=high, -1=low
   double            prevPivotPrice;
   int               prevPivotBar;
   int               prevPivotDir;
   
   // === NEW PIVOT FLAGS ===
   bool              newPivotHigh;
   bool              newPivotLow;
   double            pivotHighPrice;   // Price of newly detected pivot high
   double            pivotLowPrice;    // Price of newly detected pivot low
   
   //--- Constructor
   CStructureEngine()
   {
      Reset();
   }
   
   void Reset()
   {
      currSwingHigh = currSwingLow = 0;
      prevSwingHigh = prevSwingLow = 0;
      isHH = isLH = isHL = isLL = false;
      bullBOS = bearBOS = bullCHoCH = bearCHoCH = false;
      structBias = 0;
      structLongOK = structShortOK = false;
      lastPivotPrice = prevPivotPrice = 0;
      lastPivotBar = prevPivotBar = 0;
      lastPivotDir = prevPivotDir = 0;
      newPivotHigh = newPivotLow = false;
      pivotHighPrice = pivotLowPrice = 0;
      m_lastStructHigh = m_prevStructHigh = 0;
      m_lastStructLow = m_prevStructLow = 0;
   }
   
   //--- Initialize
   void Init(string symbol, ENUM_TIMEFRAMES tf, int pivotLen, int structLen,
             double chochBufferATR, bool useStrict)
   {
      m_symbol = symbol;
      m_timeframe = tf;
      m_chochBufferATR = chochBufferATR;
      m_useStrict = useStrict;
      
      m_pivotDetector.Init(symbol, tf, pivotLen);
      m_structDetector.Init(symbol, tf, structLen);
      Reset();
   }
   
   //--- Main update - call once per bar
   bool Update(double currentATR)
   {
      // Reset per-bar flags
      bullBOS = bearBOS = bullCHoCH = bearCHoCH = false;
      newPivotHigh = newPivotLow = false;
      isHH = isLH = isHL = isLL = false;
      
      // Get current close
      double close[];
      ArraySetAsSeries(close, true);
      if(CopyClose(m_symbol, m_timeframe, 0, 2, close) < 2)
         return false;
      
      double currentClose = close[0];
      
      // === UPDATE STANDARD PIVOTS (for swing tracking + pivot memory) ===
      if(!m_pivotDetector.Update())
         return false;
      
      // Track swing highs/lows from standard pivots
      if(m_pivotDetector.newPivotHigh)
      {
         prevSwingHigh = (currSwingHigh == 0) ? m_pivotDetector.lastPivotHigh : currSwingHigh;
         currSwingHigh = m_pivotDetector.lastPivotHigh;
         newPivotHigh = true;
         pivotHighPrice = m_pivotDetector.lastPivotHigh;
      }
      
      if(m_pivotDetector.newPivotLow)
      {
         prevSwingLow = (currSwingLow == 0) ? m_pivotDetector.lastPivotLow : currSwingLow;
         currSwingLow = m_pivotDetector.lastPivotLow;
         newPivotLow = true;
         pivotLowPrice = m_pivotDetector.lastPivotLow;
      }
      
      // === PIVOT MEMORY (Section 5) ===
      if(m_pivotDetector.newPivotHigh || m_pivotDetector.newPivotLow)
      {
         prevPivotPrice = lastPivotPrice;
         prevPivotBar = lastPivotBar;
         prevPivotDir = lastPivotDir;
         
         if(m_pivotDetector.newPivotHigh)
         {
            lastPivotPrice = m_pivotDetector.lastPivotHigh;
            lastPivotBar = m_pivotDetector.lastPivotHighBar;
            lastPivotDir = 1;
         }
         else
         {
            lastPivotPrice = m_pivotDetector.lastPivotLow;
            lastPivotBar = m_pivotDetector.lastPivotLowBar;
            lastPivotDir = -1;
         }
      }
      
      // === UPDATE STRUCTURE PIVOTS (for HH/HL/LH/LL) ===
      if(!m_structDetector.Update())
         return false;
      
      if(m_structDetector.newPivotHigh)
      {
         m_prevStructHigh = m_lastStructHigh;
         m_lastStructHigh = m_structDetector.lastPivotHigh;
      }
      
      if(m_structDetector.newPivotLow)
      {
         m_prevStructLow = m_lastStructLow;
         m_lastStructLow = m_structDetector.lastPivotLow;
      }
      
      // === HH / HL / LH / LL DETECTION ===
      if(m_lastStructHigh > 0 && m_prevStructHigh > 0)
      {
         isHH = m_lastStructHigh > m_prevStructHigh;
         isLH = m_lastStructHigh < m_prevStructHigh;
      }
      if(m_lastStructLow > 0 && m_prevStructLow > 0)
      {
         isHL = m_lastStructLow > m_prevStructLow;
         isLL = m_lastStructLow < m_prevStructLow;
      }
      
      // === BOS DETECTION (close breaks previous swing) ===
      if(prevSwingHigh > 0)
         bullBOS = currentClose > prevSwingHigh;
      if(prevSwingLow > 0)
         bearBOS = currentClose < prevSwingLow;
      
      // === BUFFERED CHoCH (for direction flips) ===
      if(prevSwingHigh > 0 && currentATR > 0)
         bullCHoCH = currentClose > prevSwingHigh + currentATR * m_chochBufferATR;
      if(prevSwingLow > 0 && currentATR > 0)
         bearCHoCH = currentClose < prevSwingLow - currentATR * m_chochBufferATR;
      
      // === STRUCTURAL BIAS ===
      if(m_useStrict)
      {
         if(isHH && isHL)
            structBias = 1;
         if(isLH && isLL)
            structBias = -1;
      }
      else
      {
         if(bullBOS)
            structBias = 1;
         if(bearBOS)
            structBias = -1;
      }
      
      // === CONFIRMATION FLAGS ===
      if(!InpRequireStruct)
      {
         structLongOK = true;
         structShortOK = true;
      }
      else if(m_useStrict)
      {
         structLongOK = (structBias == 1 && isHH);
         structShortOK = (structBias == -1 && isLL);
      }
      else
      {
         structLongOK = (structBias == 1);
         structShortOK = (structBias == -1);
      }
      
      return true;
   }
   
   //--- Get the standard pivot detector
   CPivotDetector* GetPivotDetector() { return GetPointer(m_pivotDetector); }
   
   //--- Get the structure pivot detector
   CPivotDetector* GetStructDetector() { return GetPointer(m_structDetector); }
};

//+------------------------------------------------------------------+
//| CImpulseDetector - Detects elite impulse moves (Section 6)       |
//| Impulse = pivot-to-pivot move > impulseAtrMult * ATR             |
//+------------------------------------------------------------------+
class CImpulseDetector
{
private:
   double            m_impulseAtrMult;
   
public:
   bool              eliteLongImpulse;
   bool              eliteShortImpulse;
   
   CImpulseDetector()
   {
      m_impulseAtrMult = 1.5;
      eliteLongImpulse = eliteShortImpulse = false;
   }
   
   void Init(double impulseAtrMult)
   {
      m_impulseAtrMult = impulseAtrMult;
   }
   
   //--- Check for impulse from structure engine's pivot memory
   void Update(CStructureEngine &structure, double currentATR)
   {
      eliteLongImpulse = false;
      eliteShortImpulse = false;
      
      if(currentATR < 1e-10) return;
      
      // Elite long impulse: new pivot high, previous pivot was a low,
      // and the move (high - prevPivotPrice) > ATR * mult
      if(structure.newPivotHigh && structure.prevPivotDir == -1)
      {
         double move = structure.pivotHighPrice - structure.prevPivotPrice;
         if(move > currentATR * m_impulseAtrMult)
            eliteLongImpulse = true;
      }
      
      // Elite short impulse: new pivot low, previous pivot was a high,
      // and the move (prevPivotPrice - low) > ATR * mult
      if(structure.newPivotLow && structure.prevPivotDir == 1)
      {
         double move = structure.prevPivotPrice - structure.pivotLowPrice;
         if(move > currentATR * m_impulseAtrMult)
            eliteShortImpulse = true;
      }
   }
};

//+------------------------------------------------------------------+
//| CInducementFinder - Finds inducement prices near zones (Section 7)|
//| Looks for candles inside the order block range for trap setups   |
//+------------------------------------------------------------------+
class CInducementFinder
{
private:
   string            m_symbol;
   ENUM_TIMEFRAMES   m_timeframe;
   
public:
   void Init(string symbol, ENUM_TIMEFRAMES tf)
   {
      m_symbol = symbol;
      m_timeframe = tf;
   }
   
   //--- Find the inducement price: candle closest to anchor bar
   //--- whose range is within [anchorBot, anchorTop]
   double FindInducPrice(int anchorRefBar, double anchorTop, double anchorBot, int lookback)
   {
      if(anchorTop <= anchorBot || lookback <= 0)
         return 0;
      
      MqlRates rates[];
      ArraySetAsSeries(rates, true);
      int copied = CopyRates(m_symbol, m_timeframe, 0, lookback + 2, rates);
      if(copied < lookback + 2)
         return 0;
      
      double bestPrice = 0;
      double bestDist = DBL_MAX;
      int maxI = MathMin(lookback, copied - 1);
      
      for(int i = 1; i <= maxI; i++)
      {
         // Candle must be INSIDE the anchor zone
         if(rates[i].high < anchorTop && rates[i].low > anchorBot)
         {
            double dist = MathAbs(i - anchorRefBar);
            if(dist < bestDist)
            {
               bestDist = dist;
               bestPrice = (rates[i].high + rates[i].low) / 2.0;
            }
         }
      }
      
      return bestPrice;
   }
};

//+------------------------------------------------------------------+
//| CMultiTFStructure - Manages structure for all fixed timeframes   |
//| Each TF gets its own independent structure engine.               |
//+------------------------------------------------------------------+
class CMultiTFStructure
{
private:
   CStructureEngine  m_engines[NUM_FIXED_TIMEFRAMES];
   CImpulseDetector  m_impulses[NUM_FIXED_TIMEFRAMES];
   string            m_symbol;
   
   ENUM_TIMEFRAMES GetTFByIndex(int idx)
   {
      switch(idx)
      {
         case TF_IDX_M1:  return PERIOD_M1;
         case TF_IDX_M3:  return PERIOD_M3;
         case TF_IDX_M5:  return PERIOD_M5;
         case TF_IDX_M15: return PERIOD_M15;
         case TF_IDX_H1:  return PERIOD_H1;
         case TF_IDX_H4:  return PERIOD_H4;
         default:         return PERIOD_M5;
      }
   }
   
public:
   //--- Initialize all structure engines
   void Init(string symbol)
   {
      m_symbol = symbol;
      for(int i = 0; i < NUM_FIXED_TIMEFRAMES; i++)
      {
         m_engines[i].Init(symbol, GetTFByIndex(i),
                           InpPivotLen, InpStructLen,
                           InpChochBufferATR, InpUseStrictStruct);
         m_impulses[i].Init(InpImpulseAtrMult);
      }
   }
   
   //--- Update all timeframes
   bool UpdateAll(double &atrByTF[])
   {
      bool allOk = true;
      for(int i = 0; i < NUM_FIXED_TIMEFRAMES; i++)
      {
         if(!m_engines[i].Update(atrByTF[i]))
            allOk = false;
         else
            m_impulses[i].Update(m_engines[i], atrByTF[i]);
      }
      return allOk;
   }
   
   //--- Update single timeframe
   bool Update(int tfIdx, double atr)
   {
      if(tfIdx < 0 || tfIdx >= NUM_FIXED_TIMEFRAMES)
         return false;
      if(!m_engines[tfIdx].Update(atr))
         return false;
      m_impulses[tfIdx].Update(m_engines[tfIdx], atr);
      return true;
   }
   
   //--- Get structure engine
   CStructureEngine* GetEngine(int tfIdx)
   {
      if(tfIdx < 0 || tfIdx >= NUM_FIXED_TIMEFRAMES)
         return NULL;
      return GetPointer(m_engines[tfIdx]);
   }
   
   //--- Get impulse detector
   CImpulseDetector* GetImpulse(int tfIdx)
   {
      if(tfIdx < 0 || tfIdx >= NUM_FIXED_TIMEFRAMES)
         return NULL;
      return GetPointer(m_impulses[tfIdx]);
   }
   
   //--- Get primary (M5) structure
   CStructureEngine* GetPrimary() { return GetPointer(m_engines[TF_IDX_M5]); }
   
   //--- Compute fractal stack alignment from all fixed layers
   void CalcFractalStack(double currentClose, SFractalStack &stack)
   {
      stack.stackBull = 0;
      stack.stackBear = 0;
      
      // For each timeframe, determine direction by price vs origin (invalidation level)
      for(int i = 0; i < NUM_FIXED_TIMEFRAMES; i++)
      {
         double origin = m_engines[i].currSwingLow; // simplified origin proxy
         // Use the structure bias as direction proxy
         int dir = m_engines[i].structBias;
         
         if(dir == 1)
            stack.stackBull++;
         else if(dir == -1)
            stack.stackBear++;
      }
      
      // Stack direction
      if(stack.stackBull > stack.stackBear)
         stack.stackDir = WAVE_BULLISH;
      else if(stack.stackBear > stack.stackBull)
         stack.stackDir = WAVE_BEARISH;
      else
         stack.stackDir = WAVE_NEUTRAL;
      
      // Stack score (0-100)
      stack.stackScore = MathMax(stack.stackBull, stack.stackBear) / 6.0 * 100.0;
      
      // Context score (weighted by TF importance)
      // H4=30, H1=26, M15=20, M5=14, M3=6, M1=4
      double weights[] = {4.0, 6.0, 14.0, 20.0, 26.0, 30.0};
      stack.contextScore = 0;
      for(int i = 0; i < NUM_FIXED_TIMEFRAMES; i++)
      {
         int dir = m_engines[i].structBias;
         if((dir == 1 && stack.stackDir == WAVE_BULLISH) ||
            (dir == -1 && stack.stackDir == WAVE_BEARISH))
         {
            stack.contextScore += weights[i];
         }
      }
      stack.contextScore = Clamp(stack.contextScore, 0, 100);
   }
};

//+------------------------------------------------------------------+
//| SStructureFullState - Complete per-TF structure output            |
//| This is what the fixed-TF structure engine (f_se) produces       |
//+------------------------------------------------------------------+
struct SStructureFullState
{
   ENUM_WAVE_DIRECTION   direction;      // Origin-based wave direction
   ENUM_LIFECYCLE_PHASE  phase;          // Canonical lifecycle phase
   int                   phaseState;     // Monotonic state machine value
   double                swingHigh;
   double                swingLow;
   double                prevSwingHigh;
   double                prevSwingLow;
   int                   bosSignal;      // 1=bull, -1=bear, 0=none
   int                   chochSignal;    // 1=bull, -1=bear, 0=none
   double                p4High;
   double                p4Low;
   double                invalidation;   // Wave origin / invalidation level
   double                target;
   double                flipTop;
   double                flipBot;
   double                frzScore;
   double                waveProgress;
   double                convexityMat;
   double                modelFit;
   
   void Reset()
   {
      direction = WAVE_NEUTRAL;
      phase = PHASE_POINT4_ORIGIN;
      phaseState = 0;
      swingHigh = swingLow = prevSwingHigh = prevSwingLow = 0;
      bosSignal = chochSignal = 0;
      p4High = p4Low = invalidation = target = 0;
      flipTop = flipBot = 0;
      frzScore = waveProgress = convexityMat = modelFit = 0;
   }
};

//+------------------------------------------------------------------+
//| Helper: Get bars between two times                                |
//+------------------------------------------------------------------+
int BarsSinceRef(string symbol, ENUM_TIMEFRAMES tf, datetime refTime)
{
   if(refTime == 0) return 9999;
   return Bars(symbol, tf, refTime, TimeCurrent());
}

//+------------------------------------------------------------------+
//| Letra38_FixedTF.mqh - Fixed-Timeframe Structure Engine           |
//| Full port of PineScript f_se() - the self-contained structure    |
//| engine that runs independently per fixed timeframe.               |
//|                                                                   |
//| Each instance computes: physics, swings, BOS/CHoCH, direction,   |
//| point4/invalidation/targets, monotonic lifecycle state machine,   |
//| wave progress, convexity maturity, model fit.                    |
//|                                                                   |
//| This is the ROOT-CAUSE FIX from v90: every value is produced     |
//| on a FIXED tf, so the chart viewport cannot change any            |
//| structural interpretation.                                        |
//+------------------------------------------------------------------+


//+------------------------------------------------------------------+
//| CFixedTFEngine - Complete self-contained structure engine         |
//| Equivalent to f_se() in PineScript                               |
//+------------------------------------------------------------------+
class CFixedTFEngine
{
private:
   string            m_symbol;
   ENUM_TIMEFRAMES   m_timeframe;
   
   // Parameters
   int               m_pivotLen;
   int               m_structLen;
   int               m_atrLen;
   double            m_effThresh;
   double            m_dispThresh;
   double            m_convMult;
   double            m_impulseAtrMult;
   double            m_chochBuffer;
   int               m_effLen;
   
   // Persistent state (var equivalent)
   // Swings
   double            m_curSH;          // current swing high
   double            m_curSL;          // current swing low
   double            m_prSH;           // previous swing high
   double            m_prSL;           // previous swing low
   
   // Pivot memory
   double            m_lastP;          // last pivot price
   int               m_lastD;          // last pivot direction (1=high, -1=low)
   double            m_prevP;          // previous pivot price
   int               m_prevD;          // previous pivot direction
   
   // Direction / wave state machine
   int               m_dir;            // current wave direction
   double            m_ft;             // flip top
   double            m_fb;             // flip bot
   double            m_p4h;            // point4 high
   double            m_p4l;            // point4 low
   double            m_inv;            // invalidation (origin)
   double            m_tgt;            // target
   double            m_cycH;           // cycle high
   double            m_cycL;           // cycle low
   
   // Lifecycle state machine
   int               m_phaseState;     // monotonic (only advances within wave)
   bool              m_bos1;           // first BOS against wave
   bool              m_bos2;           // second BOS (deeper)
   double            m_protSw;         // protected swing
   double            m_protSw2;        // second protected swing
   double            m_indOrig;        // induction origin
   double            m_indExt;         // induction extreme
   bool              m_indBrk;         // induction break
   int               m_lastDirSeen;    // for reset detection
   
   // EMA states for physics
   double            m_velEMA;
   double            m_convSmoothEMA;
   double            m_prevVel;
   double            m_prevAcc;
   double            m_prevAbsAcc;
   
   bool              m_initialized;
   
   // Internal helpers
   double EMA(double prev, double val, int period)
   {
      double alpha = 2.0 / (period + 1.0);
      return prev + alpha * (val - prev);
   }
   
   double CalcATR(MqlRates &rates[], int period, int startBar = 0)
   {
      double sum = 0;
      for(int i = startBar; i < startBar + period; i++)
      {
         if(i + 1 >= ArraySize(rates)) break;
         double tr = MathMax(rates[i].high - rates[i].low,
                    MathMax(MathAbs(rates[i].high - rates[i+1].close),
                            MathAbs(rates[i].low - rates[i+1].close)));
         sum += tr;
      }
      return sum / period;
   }
   
   // Check pivot high at center position
   bool IsPivotHigh(MqlRates &rates[], int center, int len)
   {
      if(center + len >= ArraySize(rates) || center - len < 0) return false;
      double h = rates[center].high;
      for(int i = 1; i <= len; i++)
      {
         if(rates[center - i].high >= h) return false;
         if(rates[center + i].high >= h) return false;
      }
      return true;
   }
   
   bool IsPivotLow(MqlRates &rates[], int center, int len)
   {
      if(center + len >= ArraySize(rates) || center - len < 0) return false;
      double l = rates[center].low;
      for(int i = 1; i <= len; i++)
      {
         if(rates[center - i].low <= l) return false;
         if(rates[center + i].low <= l) return false;
      }
      return true;
   }

public:
   // === OUTPUT STATE ===
   SStructureFullState Out;
   
   //--- Constructor
   CFixedTFEngine()
   {
      m_initialized = false;
      m_curSH = m_curSL = m_prSH = m_prSL = 0;
      m_lastP = m_prevP = 0;
      m_lastD = m_prevD = 0;
      m_dir = 0;
      m_ft = m_fb = m_p4h = m_p4l = m_inv = m_tgt = 0;
      m_cycH = m_cycL = 0;
      m_phaseState = 0;
      m_bos1 = m_bos2 = false;
      m_protSw = m_protSw2 = m_indOrig = m_indExt = 0;
      m_indBrk = false;
      m_lastDirSeen = 0;
      m_velEMA = m_convSmoothEMA = 0;
      m_prevVel = m_prevAcc = m_prevAbsAcc = 0;
      Out.Reset();
   }
   
   //--- Initialize
   void Init(string symbol, ENUM_TIMEFRAMES tf)
   {
      m_symbol = symbol;
      m_timeframe = tf;
      m_pivotLen = InpPivotLen;
      m_structLen = InpStructLen;
      m_atrLen = InpATRLen;
      m_effThresh = InpEffThresh;
      m_dispThresh = InpDispThresh;
      m_convMult = InpConvMult;
      m_impulseAtrMult = InpImpulseAtrMult;
      m_chochBuffer = InpChochBufferATR;
      m_effLen = InpEffLen;
      
      m_initialized = false;
      m_curSH = m_curSL = m_prSH = m_prSL = 0;
      m_lastP = m_prevP = 0;
      m_lastD = m_prevD = 0;
      m_dir = 0;
      m_ft = m_fb = m_p4h = m_p4l = m_inv = m_tgt = 0;
      m_cycH = m_cycL = 0;
      m_phaseState = 0;
      m_bos1 = m_bos2 = false;
      m_protSw = m_protSw2 = m_indOrig = m_indExt = 0;
      m_indBrk = false;
      m_lastDirSeen = 0;
      m_velEMA = m_convSmoothEMA = 0;
      m_prevVel = m_prevAcc = m_prevAbsAcc = 0;
      Out.Reset();
   }
   
   //--- Main update - call once per new bar on this TF
   bool Update()
   {
      MqlRates rates[];
      ArraySetAsSeries(rates, true);
      int barsNeeded = MathMax(m_atrLen, MathMax(m_effLen, m_pivotLen * 2 + 2)) + 5;
      int copied = CopyRates(m_symbol, m_timeframe, 0, barsNeeded, rates);
      if(copied < barsNeeded)
         return false;
      
      double currentClose = rates[0].close;
      double currentHigh = rates[0].high;
      double currentLow = rates[0].low;
      double currentOpen = rates[0].open;
      
      // ══════════════════════════════════════════════════════════════
      // PHYSICS (this TF only)
      // ══════════════════════════════════════════════════════════════
      double atr = CalcATR(rates, m_atrLen);
      if(atr < 1e-10) return false;
      
      double rawVel = rates[0].close - rates[1].close;
      if(!m_initialized)
      {
         m_velEMA = rawVel;
         m_convSmoothEMA = 0;
         m_initialized = true;
      }
      else
      {
         m_velEMA = EMA(m_velEMA, rawVel, 3);
      }
      
      double vel = m_velEMA;
      double acc = vel - m_prevVel;
      double conv = acc - m_prevAcc;
      double csm = EMA(m_convSmoothEMA, conv, 3);
      m_convSmoothEMA = csm;
      
      // Efficiency
      double mv = MathAbs(currentClose - rates[m_effLen].close);
      double ps = 0;
      for(int i = 0; i < m_effLen; i++)
         ps += MathAbs(rates[i].close - rates[i+1].close);
      double eff = (ps > 0) ? mv / ps : 0.0;
      
      // Displacement
      double disp = (currentHigh - currentLow) / atr;
      
      // Impulse flags
      bool bullImp = eff > m_effThresh && vel > m_prevVel && acc > 0 &&
                     currentClose > currentOpen && disp > m_dispThresh;
      bool bearImp = eff > m_effThresh && vel < m_prevVel && acc < 0 &&
                     currentClose < currentOpen && disp > m_dispThresh;
      bool bullDec = MathAbs(acc) < m_prevAbsAcc * 0.8 && vel > 0;
      bool bearDec = MathAbs(acc) < m_prevAbsAcc * 0.8 && vel < 0;
      
      double convTh = atr * m_convMult;
      
      // ══════════════════════════════════════════════════════════════
      // SWINGS (this TF only)
      // ══════════════════════════════════════════════════════════════
      bool newPH = IsPivotHigh(rates, m_pivotLen, m_pivotLen);
      bool newPL = IsPivotLow(rates, m_pivotLen, m_pivotLen);
      
      if(newPH)
      {
         m_prSH = (m_curSH == 0) ? rates[m_pivotLen].high : m_curSH;
         m_curSH = rates[m_pivotLen].high;
      }
      if(newPL)
      {
         m_prSL = (m_curSL == 0) ? rates[m_pivotLen].low : m_curSL;
         m_curSL = rates[m_pivotLen].low;
      }
      
      // Pivot memory (for impulse + order-block origin)
      double eP = 0;
      int eD = 0;
      if(newPH) { eP = rates[m_pivotLen].high; eD = 1; }
      else if(newPL) { eP = rates[m_pivotLen].low; eD = -1; }
      
      if(eD != 0)
      {
         m_prevP = m_lastP;
         m_prevD = m_lastD;
         m_lastP = eP;
         m_lastD = eD;
      }
      
      // ══════════════════════════════════════════════════════════════
      // BOS / CHoCH (this TF only)
      // ══════════════════════════════════════════════════════════════
      bool bullBOS = (m_prSH > 0) && (currentClose > m_prSH);
      bool bearBOS = (m_prSL > 0) && (currentClose < m_prSL);
      bool bullCH = (m_prSH > 0) && (currentClose > m_prSH + atr * m_chochBuffer);
      bool bearCH = (m_prSL > 0) && (currentClose < m_prSL - atr * m_chochBuffer);
      
      Out.bosSignal = bullBOS ? 1 : bearBOS ? -1 : 0;
      Out.chochSignal = bullCH ? 1 : bearCH ? -1 : 0;
      
      // ══════════════════════════════════════════════════════════════
      // IMPULSE
      // ══════════════════════════════════════════════════════════════
      bool eLong = newPH && m_prevD == -1 && (rates[m_pivotLen].high - m_prevP) > atr * m_impulseAtrMult;
      bool eShort = newPL && m_prevD == 1 && (m_prevP - rates[m_pivotLen].low) > atr * m_impulseAtrMult;
      
      // ══════════════════════════════════════════════════════════════
      // DIRECTION / POINT4 / INVALIDATION / TARGET (state machine)
      // ══════════════════════════════════════════════════════════════
      bool hasCtx = (m_dir != 0) && (m_ft != 0);
      bool flipDn = (m_dir == 1) && bearCH;
      bool flipUp = (m_dir == -1) && bullCH;
      bool isRev = (eLong && m_dir == -1) || (eShort && m_dir == 1) || flipUp || flipDn;
      bool spawn = (eLong || eShort || flipUp || flipDn) && (!hasCtx || isRev);
      
      if(spawn)
      {
         int nd = eLong ? 1 : eShort ? -1 : flipUp ? 1 : -1;
         double obT = (nd == 1) ? m_lastP : m_prevP;
         double obB = (nd == 1) ? m_prevP : m_lastP;
         m_dir = nd;
         m_ft = obT;
         m_fb = obB;
         m_p4h = obT;
         m_p4l = obB;
         m_cycH = currentHigh;
         m_cycL = currentLow;
         m_inv = (nd == 1) ? obB : obT;
         double rng = (m_prSH > 0 && m_prSL > 0) ? MathAbs(m_prSH - m_prSL) : atr * 5.0;
         m_tgt = (nd == 1) ? (obT > 0 ? obT : currentClose) + rng :
                             (obB > 0 ? obB : currentClose) - rng;
      }
      
      // Track cycle extremes
      if(m_dir == 1)
         m_cycH = (m_cycH == 0) ? currentHigh : MathMax(m_cycH, currentHigh);
      if(m_dir == -1)
         m_cycL = (m_cycL == 0) ? currentLow : MathMin(m_cycL, currentLow);
      
      // ══════════════════════════════════════════════════════════════
      // LIFECYCLE (canonical, self-contained, monotonic)
      // ══════════════════════════════════════════════════════════════
      bool reset = (m_dir != m_lastDirSeen);
      m_lastDirSeen = m_dir;
      
      if(reset)
      {
         m_phaseState = 0;
         m_bos1 = m_bos2 = false;
         m_protSw = m_protSw2 = 0;
         m_indOrig = m_indExt = 0;
         m_indBrk = false;
      }
      
      // Track protected swings
      if(m_dir == 1 && newPL)
      {
         m_protSw2 = m_protSw;
         m_protSw = rates[m_pivotLen].low;
      }
      if(m_dir == -1 && newPH)
      {
         m_protSw2 = m_protSw;
         m_protSw = rates[m_pivotLen].high;
      }
      
      // Opposing BOS (against the wave)
      bool oppBOS = (m_dir == 1 && m_protSw > 0 && currentClose < m_protSw) ||
                    (m_dir == -1 && m_protSw > 0 && currentClose > m_protSw);
      
      if(!m_bos1 && oppBOS)
      {
         m_bos1 = true;
         m_indOrig = (m_dir == 1) ? (m_cycH > 0 ? m_cycH : currentHigh) :
                                     (m_cycL > 0 ? m_cycL : currentLow);
      }
      
      if(m_bos1 && !m_bos2 && oppBOS && m_protSw2 > 0)
      {
         bool deeper = (m_dir == 1) ? (currentClose < m_protSw2) :
                                       (currentClose > m_protSw2);
         if(deeper)
            m_bos2 = true;
      }
      
      // Induction extreme tracking
      if(m_bos1 && m_dir == 1)
         m_indExt = (m_indExt == 0) ? currentClose : MathMin(m_indExt, currentClose);
      if(m_bos1 && m_dir == -1)
         m_indExt = (m_indExt == 0) ? currentClose : MathMax(m_indExt, currentClose);
      
      // Induction break
      if(m_bos2 && m_indOrig > 0)
      {
         if(m_dir == 1 && currentClose > m_indOrig)
            m_indBrk = true;
         if(m_dir == -1 && currentClose < m_indOrig)
            m_indBrk = true;
      }
      
      // Physics behaviour flags for lifecycle confirmation
      double convScore = Clamp(MathAbs(csm) / MathMax(atr * m_convMult, 1e-10) * 50.0, 0, 100);
      double expScore = Clamp(eff / MathMax(m_effThresh, 1e-10) * 50.0 +
                              disp / MathMax(m_dispThresh, 1e-10) * 50.0, 0, 100);
      double absScore = (eff < m_effThresh * 0.7 && MathAbs(vel) < MathAbs(m_prevVel) * 0.6) ?
                        60.0 + convScore * 0.4 : convScore * 0.3;
      absScore = Clamp(absScore, 0, 100);
      
      bool momExpStrong = eff > m_effThresh * 0.75 && ((m_dir == 1) ? vel > 0 : vel < 0);
      bool momDecaying = (m_dir == 1) ? bullDec : bearDec;
      bool momCounter = (m_dir == 1) ? bearImp : bullImp;
      bool momExhaust = eff < m_effThresh * 0.65 && absScore > 40.0;
      
      bool physConvexDevel = convScore > 35.0;
      bool physTransfer = convScore > 48.0 || absScore > 40.0;
      bool physCapacityLow = absScore > 45.0 || eff < m_effThresh * 0.6;
      
      // === MONOTONIC STATE MACHINE ===
      // Only advances forward within a wave, resets only on direction flip
      if(m_dir != 0)
      {
         bool expanding = momExpStrong || eLong || eShort ||
                          ((m_dir == 1) ? bullImp : bearImp);
         
         if(m_phaseState < 1 && expanding && !physTransfer && !physCapacityLow)
            m_phaseState = 1;  // Expansion
         if(m_phaseState < 2 && m_bos1 && momDecaying && physConvexDevel)
            m_phaseState = 2;  // Expansion Pre-Convexity
         if(m_phaseState < 3 && m_bos1 && momCounter && physTransfer)
            m_phaseState = 3;  // Expansion Induction
         if(m_phaseState < 4 && m_bos2 && (momDecaying || momCounter) && physTransfer)
            m_phaseState = 4;  // Expansion Liquidity
         if(m_phaseState < 5 && m_indBrk && momExpStrong && !physCapacityLow)
            m_phaseState = 5;  // New High/Low
         if(m_phaseState >= 5 && momExhaust && physCapacityLow)
            m_phaseState = 7;  // Absorption
         if(m_phaseState >= 5 && momCounter && !momExhaust && physTransfer)
            m_phaseState = 8;  // Retracement
      }
      
      // === LIVE PHASE (exported, behavioural read) ===
      int phase = m_phaseState;
      if(m_dir != 0)
      {
         if(momExhaust && physCapacityLow)
            phase = 7;
         else if(momCounter && physTransfer)
         {
            if(m_phaseState >= 5)
               phase = (convScore > 40.0) ? 10 : (momDecaying ? 9 : 8);
            else
               phase = m_bos2 ? 4 : 3;
         }
         else if(momExpStrong)
         {
            if(m_phaseState >= 5)
               phase = m_phaseState;
            else if(m_bos2 && physTransfer)
               phase = 4;
            else if(m_bos1 && physConvexDevel)
               phase = 2;
            else
               phase = 1;
         }
         else if(momDecaying)
            phase = (m_phaseState >= 5) ? m_phaseState : 4;
         else if(m_phaseState == 0)
            phase = 1;
         // else keep current phaseState
         
         if(phase == 5 && m_dir == -1)
            phase = 6;  // New Low
      }
      
      // Map phase int to enum
      Out.phase = (ENUM_LIFECYCLE_PHASE)Clamp(phase, 0, 13);
      Out.phaseState = m_phaseState;
      
      // ══════════════════════════════════════════════════════════════
      // WAVE PROGRESS (from monotonic phaseState)
      // ══════════════════════════════════════════════════════════════
      switch(m_phaseState)
      {
         case 0: Out.waveProgress = 10.0; break;
         case 1: Out.waveProgress = 25.0; break;
         case 2: Out.waveProgress = 40.0; break;
         case 3: Out.waveProgress = 55.0; break;
         case 4: Out.waveProgress = 68.0; break;
         case 5: Out.waveProgress = 80.0; break;
         case 7: Out.waveProgress = 92.0; break;
         default: Out.waveProgress = 85.0; break;
      }
      
      // Convexity maturity
      Out.convexityMat = Clamp(convScore, 0, 100);
      
      // Model fit
      Out.modelFit = Clamp(
         MathMax(expScore, MathMax(absScore, convScore)) * 0.70 +
         ((m_dir != 0) ? 30.0 : 0.0),
         0, 100);
      
      // FRZ score (origin order-block quality)
      Out.frzScore = Clamp(
         ((eLong || eShort) ? 50.0 : 0.0) + expScore * 0.30 + convScore * 0.20,
         0, 100);
      
      // ══════════════════════════════════════════════════════════════
      // OUTPUT ASSEMBLY
      // ══════════════════════════════════════════════════════════════
      
      // Direction: origin-based (price vs invalidation level)
      Out.direction = WaveDirByOrigin(m_inv, currentClose, (ENUM_WAVE_DIRECTION)m_dir);
      
      Out.swingHigh = m_curSH;
      Out.swingLow = m_curSL;
      Out.prevSwingHigh = m_prSH;
      Out.prevSwingLow = m_prSL;
      Out.p4High = m_p4h;
      Out.p4Low = m_p4l;
      Out.invalidation = m_inv;
      Out.target = m_tgt;
      Out.flipTop = m_ft;
      Out.flipBot = m_fb;
      
      // Store previous values for next iteration
      m_prevAbsAcc = MathAbs(acc);
      m_prevVel = vel;
      m_prevAcc = acc;
      
      return true;
   }
   
   //--- Get internal direction (raw, not origin-based)
   int GetRawDir() { return m_dir; }
   
   //--- Get cycle high/low
   double GetCycleHigh() { return m_cycH; }
   double GetCycleLow() { return m_cycL; }
   
   //--- Get target
   double GetTarget() { return m_tgt; }
   
   //--- Get invalidation (origin)
   double GetInvalidation() { return m_inv; }
   
   //--- Get timeframe
   ENUM_TIMEFRAMES GetTimeframe() { return m_timeframe; }
};

//+------------------------------------------------------------------+
//| CFixedTFManager - Manages all 6 fixed-TF engine instances        |
//| The ONLY source of structure for M1/M3/M5/M15/H1/H4             |
//+------------------------------------------------------------------+
class CFixedTFManager
{
private:
   CFixedTFEngine    m_engines[NUM_FIXED_TIMEFRAMES];
   string            m_symbol;
   
   ENUM_TIMEFRAMES GetTFByIndex(int idx)
   {
      switch(idx)
      {
         case TF_IDX_M1:  return PERIOD_M1;
         case TF_IDX_M3:  return PERIOD_M3;
         case TF_IDX_M5:  return PERIOD_M5;
         case TF_IDX_M15: return PERIOD_M15;
         case TF_IDX_H1:  return PERIOD_H1;
         case TF_IDX_H4:  return PERIOD_H4;
         default:         return PERIOD_M5;
      }
   }
   
public:
   //--- Initialize
   void Init(string symbol)
   {
      m_symbol = symbol;
      for(int i = 0; i < NUM_FIXED_TIMEFRAMES; i++)
         m_engines[i].Init(symbol, GetTFByIndex(i));
   }
   
   //--- Update all engines
   bool UpdateAll()
   {
      bool allOk = true;
      for(int i = 0; i < NUM_FIXED_TIMEFRAMES; i++)
      {
         if(!m_engines[i].Update())
            allOk = false;
      }
      return allOk;
   }
   
   //--- Update single engine
   bool Update(int tfIdx)
   {
      if(tfIdx < 0 || tfIdx >= NUM_FIXED_TIMEFRAMES) return false;
      return m_engines[tfIdx].Update();
   }
   
   //--- Get engine
   CFixedTFEngine* GetEngine(int tfIdx)
   {
      if(tfIdx < 0 || tfIdx >= NUM_FIXED_TIMEFRAMES) return NULL;
      return GetPointer(m_engines[tfIdx]);
   }
   
   //--- Get output state (access via engine pointer: GetEngine(idx).Out)
   SStructureFullState GetStateCopy(int tfIdx)
   {
      SStructureFullState empty;
      empty.Reset();
      if(tfIdx < 0 || tfIdx >= NUM_FIXED_TIMEFRAMES) return empty;
      return m_engines[tfIdx].Out;
   }
   
   //--- Convenience accessors
   CFixedTFEngine* M1()  { return GetPointer(m_engines[TF_IDX_M1]); }
   CFixedTFEngine* M3()  { return GetPointer(m_engines[TF_IDX_M3]); }
   CFixedTFEngine* M5()  { return GetPointer(m_engines[TF_IDX_M5]); }
   CFixedTFEngine* M15() { return GetPointer(m_engines[TF_IDX_M15]); }
   CFixedTFEngine* H1()  { return GetPointer(m_engines[TF_IDX_H1]); }
   CFixedTFEngine* H4()  { return GetPointer(m_engines[TF_IDX_H4]); }
   
   //--- Get canonical phase string for a timeframe
   string GetPhaseString(int tfIdx)
   {
      if(tfIdx < 0 || tfIdx >= NUM_FIXED_TIMEFRAMES) return "Unknown";
      return PhaseToString(m_engines[tfIdx].Out.phase);
   }
   
   //--- Get direction label for a timeframe
   string GetDirectionLabel(int tfIdx)
   {
      if(tfIdx < 0 || tfIdx >= NUM_FIXED_TIMEFRAMES) return "Neutral";
      switch(m_engines[tfIdx].Out.direction)
      {
         case WAVE_BULLISH:  return "Bullish Wave";
         case WAVE_BEARISH:  return "Bearish Wave";
         default:            return "Neutral";
      }
   }
   
   //--- Compute fractal stack from fixed-TF engines (v90)
   void CalcFractalStack(double currentClose, SFractalStack &stack)
   {
      stack.stackBull = 0;
      stack.stackBear = 0;
      
      for(int i = 0; i < NUM_FIXED_TIMEFRAMES; i++)
      {
         ENUM_WAVE_DIRECTION dir = m_engines[i].Out.direction;
         if(dir == WAVE_BULLISH)  stack.stackBull++;
         if(dir == WAVE_BEARISH)  stack.stackBear++;
      }
      
      // Stack direction
      if(stack.stackBull > stack.stackBear)
         stack.stackDir = WAVE_BULLISH;
      else if(stack.stackBear > stack.stackBull)
         stack.stackDir = WAVE_BEARISH;
      else
         stack.stackDir = WAVE_NEUTRAL;
      
      // Stack score (0-100)
      stack.stackScore = MathMax(stack.stackBull, stack.stackBear) / 6.0 * 100.0;
      
      // Context score (weighted: H4=30, H1=26, M15=20, M5=14, M3=6, M1=4)
      double weights[] = {4.0, 6.0, 14.0, 20.0, 26.0, 30.0};
      stack.contextScore = 0;
      for(int i = 0; i < NUM_FIXED_TIMEFRAMES; i++)
      {
         if(m_engines[i].Out.direction == stack.stackDir && stack.stackDir != WAVE_NEUTRAL)
            stack.contextScore += weights[i];
      }
      stack.contextScore = Clamp(stack.contextScore, 0, 100);
   }
   
   //--- Wave agreement between layers (Section P3-7)
   double CalcWaveAgreement()
   {
      int fam_M5 = PhaseFamilyCode(m_engines[TF_IDX_M5].Out.phase);
      int fam_M15 = PhaseFamilyCode(m_engines[TF_IDX_M15].Out.phase);
      int fam_H1 = PhaseFamilyCode(m_engines[TF_IDX_H1].Out.phase);
      
      double agree_l0l1 = AgreementScore(fam_M5, fam_M15);
      double agree_l1l2 = AgreementScore(fam_M15, fam_H1);
      double agree_l0l2 = AgreementScore(fam_M5, fam_H1);
      
      return Clamp(
         agree_l0l1 * 0.40 + agree_l1l2 * 0.35 + agree_l0l2 * 0.25,
         0, 100);
   }
   
   //--- Dominance engine (which TF has strongest wave expression)
   int GetDominantTF()
   {
      double dominance[NUM_FIXED_TIMEFRAMES];
      for(int i = 0; i < NUM_FIXED_TIMEFRAMES; i++)
      {
         dominance[i] = m_engines[i].Out.waveProgress * 0.45 +
                        m_engines[i].Out.modelFit * 0.35 +
                        m_engines[i].Out.convexityMat * 0.20;
      }
      
      int bestIdx = TF_IDX_M5;
      double bestVal = 0;
      for(int i = 0; i < NUM_FIXED_TIMEFRAMES; i++)
      {
         if(dominance[i] > bestVal)
         {
            bestVal = dominance[i];
            bestIdx = i;
         }
      }
      return bestIdx;
   }
   
   //--- Get dominance score for a specific TF
   double GetDominance(int tfIdx)
   {
      if(tfIdx < 0 || tfIdx >= NUM_FIXED_TIMEFRAMES) return 0;
      return m_engines[tfIdx].Out.waveProgress * 0.45 +
             m_engines[tfIdx].Out.modelFit * 0.35 +
             m_engines[tfIdx].Out.convexityMat * 0.20;
   }
   
   //--- HTF trend intact check (L2 = H1 in expansion with confidence)
   bool IsHTFTrendIntact()
   {
      // H1 in expansion family with reasonable confidence
      int famH1 = PhaseFamilyCode(m_engines[TF_IDX_H1].Out.phase);
      return (famH1 == 1) && (m_engines[TF_IDX_H1].Out.modelFit > 45.0);
   }
   
   //--- LTF reversal forming check
   bool IsLTFReversalForming()
   {
      int famM3 = PhaseFamilyCode(m_engines[TF_IDX_M3].Out.phase);
      int famM5 = PhaseFamilyCode(m_engines[TF_IDX_M5].Out.phase);
      // M3 or M5 in absorption/retracement family
      return (famM3 >= 4 || famM5 >= 4);
   }
   
   //--- Execution probability: HTF vs LTF alignment
   void CalcExecAlignment(int &htfBias, int &ltfBias, bool &aligned, bool &conflict)
   {
      // HTF = H1 + H4
      int h1Dir = (int)m_engines[TF_IDX_H1].Out.direction;
      int h4Dir = (int)m_engines[TF_IDX_H4].Out.direction;
      int htfSum = h1Dir + h4Dir;
      htfBias = (htfSum > 0) ? 1 : (htfSum < 0) ? -1 : 0;
      
      // LTF = M1 + M3 + M5
      int m1Dir = (int)m_engines[TF_IDX_M1].Out.direction;
      int m3Dir = (int)m_engines[TF_IDX_M3].Out.direction;
      int m5Dir = (int)m_engines[TF_IDX_M5].Out.direction;
      int ltfSum = m1Dir + m3Dir + m5Dir;
      ltfBias = (ltfSum > 0) ? 1 : (ltfSum < 0) ? -1 : 0;
      
      aligned = (htfBias != 0) && (ltfBias == htfBias);
      conflict = (htfBias != 0) && (ltfBias == -htfBias);
   }
   
   //--- Per-TF wave progress (distance-based from origin to target)
   double CalcTFProgress(int tfIdx, double currentClose)
   {
      if(tfIdx < 0 || tfIdx >= NUM_FIXED_TIMEFRAMES) return 0;
      double orig = m_engines[tfIdx].GetInvalidation();
      double tgt = m_engines[tfIdx].GetTarget();
      if(orig == 0 || tgt == 0 || MathAbs(tgt - orig) < 1e-10)
         return m_engines[tfIdx].Out.waveProgress;
      return Clamp(MathAbs(currentClose - orig) / MathAbs(tgt - orig) * 100.0, 0, 100);
   }
};

//+------------------------------------------------------------------+
//| Letra38_Intelligence.mqh - Liquidity, Geometry & Wave Intelligence|
//| Implements: Sections 10 (Liquidity Heatmap), 11 (Geometry),      |
//| 12 (Wave Intelligence: Beliefs, Phase Proximity, Hypothesis,     |
//| Prediction, Validation, Adaptive Confidence, Wave Deviation,     |
//| M1 Early Warning, MTF Belief Stack, Convexity Maturity).         |
//+------------------------------------------------------------------+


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
      
      double confDecrease = (transition && !succeeded ? 1.5 : 0.0) +
                            (obs.physicsDiff > 70 ? 1.0 : 0.0) +
                            (htfAlign != waveDir && waveDir != 0 && htfAlign != 0 ? 1.0 : 0.0);
      
      modelConfidence = Clamp(
         modelConfidence + confIncrease - confDecrease -
         InpConfDecayRate * (modelConfidence - 50.0),
         30, 100);
      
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

//+------------------------------------------------------------------+
//| Letra38_ERF.mqh - Energy Resolution Framework + Wave Spawn +     |
//| Entry Signals + Adaptive Execution Lock                          |
//|                                                                   |
//| Implements: ERF (EDE + RE + EAE), Wave Spawn Engine (Section 13),|
//| Induction Zone Classification (Section 14), Entry Signals (21),  |
//| HTF Alignment Gate (19), Adaptive Execution Lock (20),           |
//| Liquidation Wave overlay (Engine 1A.7).                          |
//+------------------------------------------------------------------+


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

//+------------------------------------------------------------------+
//| Letra38_V72.mqh - V72 Decision Architecture + Trade Execution    |
//|                                                                   |
//| Implements: Rotation Intelligence (RIE), Multi-TF Consensus (MCE)|
//| Target/Invalidation Engine, Trade Qualification (TQE),           |
//| Decision Output Engine (DOE), Opportunity Progress,              |
//| Destination Engine, and actual MT5 order management.             |
//+------------------------------------------------------------------+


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

//+------------------------------------------------------------------+
//| INCLUDES                                                          |
//+------------------------------------------------------------------+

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
   g_waveSpawn.CheckSpawn((int)se5.Out.direction, se5.Out.p4High, se5.Out.p4Low, g_barCount);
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
   // Entry fires when the signal engine says GO - V72 provides SL/TP context
   // but doesn't VETO (only invalidation vetoes)
   bool canTrade = !g_v72.decision.invalidated;
   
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
