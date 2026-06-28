//+------------------------------------------------------------------+
//| Letra38_Physics.mqh - Core Physics Engine                        |
//| Implements: ATR, Velocity, Acceleration, Convexity, Efficiency,  |
//| Displacement, and all derived boolean physics flags.              |
//|                                                                   |
//| Equivalent to PineScript Section 2 (f_phys) and Section 9        |
//| (Physics Observation Layer).                                      |
//+------------------------------------------------------------------+
#ifndef LETRA38_PHYSICS_MQH
#define LETRA38_PHYSICS_MQH

#include "Letra38_Defines.mqh"
#include "Letra38_Inputs.mqh"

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
      return &m_engines[tfIdx];
   }
   
   //--- Get the primary execution timeframe (M5) physics
   CPhysicsEngine* GetPrimary()
   {
      return &m_engines[TF_IDX_M5];
   }
   
   //--- Get physics state for a timeframe
   SPhysicsState* GetState(int tfIdx)
   {
      if(tfIdx < 0 || tfIdx >= NUM_FIXED_TIMEFRAMES)
         return NULL;
      return &m_engines[tfIdx].State;
   }
   
   //--- Get observation scores for a timeframe
   SObservationScores* GetObsScores(int tfIdx)
   {
      if(tfIdx < 0 || tfIdx >= NUM_FIXED_TIMEFRAMES)
         return NULL;
      return &m_engines[tfIdx].ObsScores;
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
   CHTFBeliefEngine* GetTF1() { return &m_tf1Engine; }
   
   //--- Get TF2 engine
   CHTFBeliefEngine* GetTF2() { return &m_tf2Engine; }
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

#endif // LETRA38_PHYSICS_MQH
