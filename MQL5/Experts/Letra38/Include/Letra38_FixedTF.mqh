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
#ifndef LETRA38_FIXEDTF_MQH
#define LETRA38_FIXEDTF_MQH

#include "Letra38_Defines.mqh"
#include "Letra38_Inputs.mqh"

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

#endif // LETRA38_FIXEDTF_MQH
