//+------------------------------------------------------------------+
//| Letra38_Inputs.mqh - All Input Parameters                        |
//| Letra 38 MT5 Expert Advisor                                       |
//+------------------------------------------------------------------+
#ifndef LETRA38_INPUTS_MQH
#define LETRA38_INPUTS_MQH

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

#endif // LETRA38_INPUTS_MQH
