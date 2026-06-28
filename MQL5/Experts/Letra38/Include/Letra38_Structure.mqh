//+------------------------------------------------------------------+
//| Letra38_Structure.mqh - Market Structure Engine                  |
//| Implements: Pivot detection, Swing tracking, BOS, CHoCH,         |
//| Structure bias, Pivot memory, Impulse detection.                 |
//|                                                                   |
//| Equivalent to PineScript Sections 4, 5, 6, 7                    |
//+------------------------------------------------------------------+
#ifndef LETRA38_STRUCTURE_MQH
#define LETRA38_STRUCTURE_MQH

#include "Letra38_Defines.mqh"
#include "Letra38_Inputs.mqh"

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
   CPivotDetector* GetPivotDetector() { return &m_pivotDetector; }
   
   //--- Get the structure pivot detector
   CPivotDetector* GetStructDetector() { return &m_structDetector; }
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
   bool UpdateAll(double atrByTF[])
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
      return &m_engines[tfIdx];
   }
   
   //--- Get impulse detector
   CImpulseDetector* GetImpulse(int tfIdx)
   {
      if(tfIdx < 0 || tfIdx >= NUM_FIXED_TIMEFRAMES)
         return NULL;
      return &m_impulses[tfIdx];
   }
   
   //--- Get primary (M5) structure
   CStructureEngine* GetPrimary() { return &m_engines[TF_IDX_M5]; }
   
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
//| Helper: Get current bar index equivalent (bars since reference)   |
//+------------------------------------------------------------------+
int BarsSinceRef(string symbol, ENUM_TIMEFRAMES tf, datetime refTime)
{
   if(refTime == 0) return 9999;
   datetime current[];
   if(CopyTime(symbol, tf, 0, 1, current) < 1) return 9999;
   int bars = iBars(symbol, tf, refTime, current[0]);
   return (bars > 0) ? bars : 0;
}

#endif // LETRA38_STRUCTURE_MQH
