//+------------------------------------------------------------------+
//| Letra38_Defines.mqh - Core Enums, Structs, Constants             |
//| Letra 38 MT5 Expert Advisor                                       |
//| Ported from PineScript v6 indicator to MT5 EA                    |
//+------------------------------------------------------------------+
#ifndef LETRA38_DEFINES_MQH
#define LETRA38_DEFINES_MQH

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

#endif // LETRA38_DEFINES_MQH
