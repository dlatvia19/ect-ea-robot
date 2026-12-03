//+------------------------------------------------------------------+
//|                                       ECT_SniperEntry_V3.mq5 |
//|  "Sniper" dashboard indicator - HalfTrend signals, NO REPAINT    |
//|  Companion to EnigmaSMC_EA (same folder). Indicator ONLY: it      |
//|  NEVER opens trades. Signals + levels + statistics on chart.      |
//|                                                                    |
//|  WHAT IT DOES                                                      |
//|   - HalfTrend line (ATR-based, amplitude x ATR) on chart, green   |
//|     in uptrend / red in downtrend, with BUY/SELL arrows on flips  |
//|   - Latest signal levels: entry, SL, TP1/TP2/TP3 (R multiples)    |
//|   - Signal statistics over history: total signals, TP1/TP2/TP3    |
//|     hit counts + %, total P/L of closed signals in pips           |
//|   - Market panel: trend, HalfTrend line, trend efficiency, ATR    |
//|     volatility, live spread                                       |
//|                                                                    |
//|  NO REPAINT: signals are confirmed ONLY on CLOSED bars. The       |
//|  indicator reads bar [1] (the last closed bar) and never the      |
//|  forming bar [0]. A signal appears only after its bar closes, so  |
//|  it can never move or disappear afterwards. The HalfTrend line    |
//|  itself is still drawn on the forming bar (normal for any          |
//|  indicator), but no arrow and no signal is produced from it.       |
//|                                                                    |
//|  DIRECTION-CORRECT LEVELS: BUY => TPs above entry, SL below.      |
//|  SELL => TPs below entry, SL above. (Screenshot aslinya kebalik   |
//|  untuk sinyal SELL-nya: TP di atas entry, SL di bawah. Bug itu    |
//|  TIDAK dicopy ke sini.)                                            |
//|  SL is the HalfTrend line value at the signal bar, widened to at  |
//|  least InpMinR_ATR x ATR if it is closer than that. R is the      |
//|  entry-to-SL distance; TP1/TP2/TP3 are R multiples from entry.     |
//|                                                                    |
//|  INSTALL (needs Windows MT5 - VPS, same as the EA)                 |
//|   1. Copy this file to  MQL5/Indicators/  in your MT5 data folder |
//|   2. Open MetaEditor (F4), open the file, press F7 to compile     |
//|   3. In MT5: Navigator > Indicators > ECT_SniperEntry_V3,     |
//|      drag it onto an XAUUSD M30 chart (works on any symbol/TF)    |
//|   4. Alerts: set InpAlertSignal = true for a pop-up Alert() on a  |
//|      new signal; for push to your phone also set InpPushSignal =  |
//|      true and enable Tools > Options > Notifications in MT5.       |
//|                                                                    |
//|  HONEST LIMITS - READ BEFORE USE                                   |
//|   - NOT compiled and NOT backtested here: this VM has no MT5 /     |
//|     MetaEditor, so the code could not be compiled on this machine. |
//|     Compile it with F7 in MetaEditor first. If the compiler        |
//|     reports an error, send the error text back and it will be      |
//|     fixed. Do NOT trust it until it compiles clean.                |
//|   - MT5 mobile (phone) CANNOT run custom indicators - desktop     |
//|     MT5 on Windows (VPS) is required, same as the EA.             |
//|   - Statistics are IN-SAMPLE history on the visible chart, not a  |
//|     backtest: past TP-hit rates do not predict future results.     |
//|     A TP counts as "reached" only if price touched it before the   |
//|     SL on a later closed bar; if one bar touches both, SL wins     |
//|     (conservative). A signal still open at the last closed bar is  |
//|     not counted in the P/L total.                                  |
//|   - No profit promise. Demo/cent first, small risk only.           |
//+------------------------------------------------------------------+
#property copyright "E.C.T SNIPER ENTRY V3 - signals only, no trading"
#property version   "1.00"
#property strict
#property indicator_chart_window
#property indicator_buffers 4
#property indicator_plots   4
//--- plot 0: HalfTrend up line
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrLime
#property indicator_style1  STYLE_SOLID
#property indicator_width1  2
#property indicator_label1  "HalfTrend Up"
//--- plot 1: HalfTrend down line
#property indicator_type2   DRAW_LINE
#property indicator_color2  clrRed
#property indicator_style2  STYLE_SOLID
#property indicator_width2  2
#property indicator_label2  "HalfTrend Down"
//--- plot 2: buy arrow
#property indicator_type3   DRAW_ARROW
#property indicator_color3  clrLime
#property indicator_width3  2
#property indicator_label3  "BUY"
//--- plot 3: sell arrow
#property indicator_type4   DRAW_ARROW
#property indicator_color4  clrRed
#property indicator_width4  2
#property indicator_label4  "SELL"

//--- inputs: HalfTrend
input int    InpAmplitude   = 2;             // HalfTrend amplitude (x ATR)
input int    InpATRPeriod   = 100;           // ATR period
input int    InpHistoryBars = 500;           // History bars for statistics
//--- inputs: signal levels (R = entry-to-SL distance)
input double InpTP1Mult     = 1.0;           // TP1 R multiple
input double InpTP2Mult     = 2.0;           // TP2 R multiple
input double InpTP3Mult     = 3.0;           // TP3 R multiple
input double InpMinR_ATR    = 1.0;           // Minimum SL distance in ATRs
//--- inputs: panel
input ENUM_BASE_CORNER InpPanelCorner = CORNER_LEFT_UPPER; // Panel corner
input int    InpPanelX      = 5;             // Panel X distance (px)
input int    InpPanelY      = 5;             // Panel Y distance (px)
input color  InpPanelBG     = C'16,20,35';   // Panel background (dark navy)
//--- inputs: drawing
input bool   InpShowArrows  = true;          // Show BUY/SELL arrows on flips
input color  InpColorUp     = clrLime;       // HalfTrend up color
input color  InpColorDown   = clrRed;        // HalfTrend down color
input color  InpColorBuy    = clrLime;       // Buy arrow color
input color  InpColorSell   = clrRed;        // Sell arrow color
//--- inputs: alerts
input bool   InpAlertSignal = false;         // Alert() on new closed-bar signal
input bool   InpPushSignal  = false;         // Push notification on new signal

//--- indicator buffers
double g_bufUp[];
double g_bufDown[];
double g_bufBuy[];
double g_bufSell[];

//--- globals
ENUM_BASE_CORNER g_corner = CORNER_LEFT_UPPER;
double g_pip = 0.0;                          // price distance of 1 pip
int    g_lastAlertBar = -1;                  // last signal bar already alerted

//--- latest-signal values (filled by OnCalculate, read by the panel)
int    g_sigBar  = -1;
int    g_sigDir  = 0;                        // +1 BUY, -1 SELL, 0 none
double g_sigEntry = 0.0, g_sigSL = 0.0;
double g_sigTP1 = 0.0, g_sigTP2 = 0.0, g_sigTP3 = 0.0;
double g_sigR = 0.0;
double g_lastResultPips = 0.0;
bool   g_lastResultClosed = false;
//--- statistics (filled by OnCalculate)
int    g_totalSig = 0, g_tp1Hit = 0, g_tp2Hit = 0, g_tp3Hit = 0;
double g_totalPips = 0.0;
int    g_closedCount = 0;
//--- market (filled by OnCalculate)
int    g_curTrend = 0;
double g_curHT = 0.0, g_curATR = 0.0, g_effPct = 0.0;

//--- panel geometry
#define PANEL_W 300
#define PANEL_H 425

//+------------------------------------------------------------------+
//| Helpers                                                          |
//+------------------------------------------------------------------+
string TFName()
{
   string s = EnumToString((ENUM_TIMEFRAMES)_Period);
   return StringSubstr(s, 7); // strip "PERIOD_" -> "M30", "H1", ...
}

string PipsStr(double pips)
{
   return ((pips >= 0.0) ? "+" : "") + DoubleToString(pips, 1);
}

string PctStr(double pct)
{
   return DoubleToString(pct, 1) + "%";
}

long AnchorForCorner(ENUM_BASE_CORNER c)
{
   switch(c)
   {
      case CORNER_LEFT_UPPER:  return ANCHOR_LEFT_UPPER;
      case CORNER_RIGHT_UPPER: return ANCHOR_RIGHT_UPPER;
      case CORNER_LEFT_LOWER:  return ANCHOR_LEFT_LOWER;
      default:                 return ANCHOR_RIGHT_LOWER;
   }
}

// Y distance for a row that sits `off` px below the panel's TOP edge.
// For lower corners the distance is measured from the chart bottom, so
// the offset is mirrored (minus one line height, the text anchor there
// is the bottom edge of the text).
int PanelY(const int off)
{
   if(g_corner == CORNER_LEFT_LOWER || g_corner == CORNER_RIGHT_LOWER)
      return InpPanelY + PANEL_H - off - 14;
   return InpPanelY + off;
}

//+------------------------------------------------------------------+
//| Panel label helpers (same pattern as EnigmaSMC_EA)                |
//+------------------------------------------------------------------+
void SnprLabel(const string name, const int x, const int y, const int size, const color clr)
{
   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
      ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
      ObjectSetInteger(0, name, OBJPROP_FONTSIZE, size);
      ObjectSetInteger(0, name, OBJPROP_CORNER, g_corner);
      ObjectSetInteger(0, name, OBJPROP_ANCHOR, AnchorForCorner(g_corner));
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   }
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
}

void SnprSet(const string name, const string text)
{
   ObjectSetString(0, name, OBJPROP_TEXT, text);
}

void CreatePanel()
{
   if(ObjectFind(0, "SNPR_BG") < 0)
   {
      ObjectCreate(0, "SNPR_BG", OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, "SNPR_BG", OBJPROP_XDISTANCE, InpPanelX);
      ObjectSetInteger(0, "SNPR_BG", OBJPROP_YDISTANCE, InpPanelY);
      ObjectSetInteger(0, "SNPR_BG", OBJPROP_XSIZE, PANEL_W);
      ObjectSetInteger(0, "SNPR_BG", OBJPROP_YSIZE, PANEL_H);
      ObjectSetInteger(0, "SNPR_BG", OBJPROP_BGCOLOR, InpPanelBG);
      ObjectSetInteger(0, "SNPR_BG", OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetInteger(0, "SNPR_BG", OBJPROP_COLOR, clrGray);
      ObjectSetInteger(0, "SNPR_BG", OBJPROP_CORNER, g_corner);
      ObjectSetInteger(0, "SNPR_BG", OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, "SNPR_BG", OBJPROP_BACK, false);
   }
   int x = InpPanelX + 12;
   SnprLabel("SNPR_L0",  x, PanelY(8),   11, clrWhite);
   SnprLabel("SNPR_L1",  x, PanelY(26),  9,  clrGray);
   SnprLabel("SNPR_L2",  x, PanelY(44),  9,  clrSteelBlue);
   SnprLabel("SNPR_L3",  x, PanelY(60),  16, clrGray);
   SnprLabel("SNPR_L4",  x, PanelY(84),  9,  clrWhite);
   SnprLabel("SNPR_L5",  x, PanelY(100), 9,  clrWhite);
   SnprLabel("SNPR_L6",  x, PanelY(116), 9,  clrWhite);
   SnprLabel("SNPR_L7",  x, PanelY(132), 9,  clrWhite);
   SnprLabel("SNPR_L8",  x, PanelY(148), 9,  clrWhite);
   SnprLabel("SNPR_L9",  x, PanelY(164), 9,  clrWhite);
   SnprLabel("SNPR_L10", x, PanelY(180), 9,  clrWhite);
   SnprLabel("SNPR_L11", x, PanelY(200), 9,  clrSteelBlue);
   SnprLabel("SNPR_L12", x, PanelY(218), 9,  clrWhite);
   SnprLabel("SNPR_L13", x, PanelY(234), 9,  clrWhite);
   SnprLabel("SNPR_L14", x, PanelY(250), 9,  clrWhite);
   SnprLabel("SNPR_L15", x, PanelY(266), 9,  clrWhite);
   SnprLabel("SNPR_L16", x, PanelY(282), 9,  clrWhite);
   SnprLabel("SNPR_L17", x, PanelY(298), 9,  clrWhite);
   SnprLabel("SNPR_L18", x, PanelY(318), 9,  clrSteelBlue);
   SnprLabel("SNPR_L19", x, PanelY(336), 14, clrGray);
   SnprLabel("SNPR_L20", x, PanelY(358), 9,  clrWhite);
   SnprLabel("SNPR_L21", x, PanelY(374), 9,  clrWhite);
   SnprLabel("SNPR_L22", x, PanelY(390), 9,  clrWhite);
   SnprLabel("SNPR_L23", x, PanelY(406), 9,  clrGray);
}

void UpdatePanel(const datetime &time[])
{
   CreatePanel();

   //--- title
   SnprSet("SNPR_L0", "E.C.T SNIPER ENTRY V3  -  HalfTrend");
   SnprSet("SNPR_L1", _Symbol + "  |  " + TFName() + "  |  HalfTrend PRO");
   SnprSet("SNPR_L2", "CURRENT SIGNAL");

   //--- current signal badge + levels
   if(g_sigBar > 0 && g_sigDir != 0)
   {
      color badgeClr = (g_sigDir == 1) ? clrLime : clrRed;
      SnprSet("SNPR_L3", (g_sigDir == 1) ? "BUY" : "SELL");
      ObjectSetInteger(0, "SNPR_L3", OBJPROP_COLOR, badgeClr);
      int barsAgo = 0;
      // last closed bar index is not passed in; recompute from array size
      // (time[] length == rates_total, last closed == size-2)
      int lastClosed = ArraySize(time) - 2;
      barsAgo = lastClosed - g_sigBar;
      SnprSet("SNPR_L4", StringFormat("Signal   %d bars ago  @ %s",
                                      barsAgo, TimeToString(time[g_sigBar], TIME_MINUTES)));
      SnprSet("SNPR_L5", "Entry price      " + DoubleToString(g_sigEntry, _Digits));
      SnprSet("SNPR_L6", "Stop loss        " + DoubleToString(g_sigSL, _Digits) +
                         "   " + PipsStr(-g_sigR / g_pip));
      SnprSet("SNPR_L7", "Take profit 1    " + DoubleToString(g_sigTP1, _Digits) +
                         "   " + PipsStr(g_sigR * InpTP1Mult / g_pip));
      SnprSet("SNPR_L8", "Take profit 2    " + DoubleToString(g_sigTP2, _Digits) +
                         "   " + PipsStr(g_sigR * InpTP2Mult / g_pip));
      SnprSet("SNPR_L9", "Take profit 3    " + DoubleToString(g_sigTP3, _Digits) +
                         "   " + PipsStr(g_sigR * InpTP3Mult / g_pip));
      SnprSet("SNPR_L10", "Result (last signal)   " + PipsStr(g_lastResultPips) +
                          (g_lastResultClosed ? "" : "  (running)"));
   }
   else
   {
      SnprSet("SNPR_L3", "NO SIGNAL");
      ObjectSetInteger(0, "SNPR_L3", OBJPROP_COLOR, clrGray);
      SnprSet("SNPR_L4", "Signal   --");
      SnprSet("SNPR_L5", "Entry price      --");
      SnprSet("SNPR_L6", "Stop loss        --");
      SnprSet("SNPR_L7", "Take profit 1    --");
      SnprSet("SNPR_L8", "Take profit 2    --");
      SnprSet("SNPR_L9", "Take profit 3    --");
      SnprSet("SNPR_L10", "Result (last signal)   --");
   }

   //--- statistics
   SnprSet("SNPR_L11", "SIGNAL STATISTICS   (history " + IntegerToString(InpHistoryBars) + " bars)");
   SnprSet("SNPR_L12", "Total signals        " + IntegerToString(g_totalSig));
   SnprSet("SNPR_L13", "Reached take profit  " + IntegerToString(g_tp1Hit));
   SnprSet("SNPR_L14", "Take profit 1 reached   " + IntegerToString(g_tp1Hit) +
                       "   " + ((g_totalSig > 0) ? PctStr(100.0 * g_tp1Hit / g_totalSig) : "--"));
   SnprSet("SNPR_L15", "Take profit 2 reached   " + IntegerToString(g_tp2Hit) +
                       "   " + ((g_totalSig > 0) ? PctStr(100.0 * g_tp2Hit / g_totalSig) : "--"));
   SnprSet("SNPR_L16", "Take profit 3 reached   " + IntegerToString(g_tp3Hit) +
                       "   " + ((g_totalSig > 0) ? PctStr(100.0 * g_tp3Hit / g_totalSig) : "--"));
   SnprSet("SNPR_L17", "Total P/L closed signals   " + PipsStr(g_totalPips) +
                       " pips  (" + IntegerToString(g_closedCount) + " closed)");

   //--- market
   SnprSet("SNPR_L18", "MARKET");
   if(g_curTrend == 1)
   {
      SnprSet("SNPR_L19", "UPTREND");
      ObjectSetInteger(0, "SNPR_L19", OBJPROP_COLOR, clrLime);
   }
   else if(g_curTrend == -1)
   {
      SnprSet("SNPR_L19", "DOWNTREND");
      ObjectSetInteger(0, "SNPR_L19", OBJPROP_COLOR, clrRed);
   }
   else
   {
      SnprSet("SNPR_L19", "--");
      ObjectSetInteger(0, "SNPR_L19", OBJPROP_COLOR, clrGray);
   }
   SnprSet("SNPR_L20", "HalfTrend line     " + DoubleToString(g_curHT, _Digits));
   SnprSet("SNPR_L21", "Trend efficiency   " + PctStr(g_effPct));
   SnprSet("SNPR_L22", "Volatility (ATR)   " + DoubleToString(g_curATR / g_pip, 1) + " pips");
   long spreadPts = SymbolInfoInteger(_Symbol, SYMBOL_SPREAD);
   SnprSet("SNPR_L23", "SPREAD  " + IntegerToString(spreadPts) + " pts      NO REPAINT");

   ChartRedraw();
}

//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
int OnInit()
{
   IndicatorSetString(INDICATOR_SHORTNAME, "E.C.T SNIPER ENTRY V3");
   IndicatorSetInteger(INDICATOR_DIGITS, _Digits);

   SetIndexBuffer(0, g_bufUp,   INDICATOR_DATA);
   SetIndexBuffer(1, g_bufDown, INDICATOR_DATA);
   SetIndexBuffer(2, g_bufBuy,  INDICATOR_DATA);
   SetIndexBuffer(3, g_bufSell, INDICATOR_DATA);

   PlotIndexSetDouble(0, PLOT_EMPTY_VALUE, 0.0);
   PlotIndexSetDouble(1, PLOT_EMPTY_VALUE, 0.0);
   PlotIndexSetDouble(2, PLOT_EMPTY_VALUE, 0.0);
   PlotIndexSetDouble(3, PLOT_EMPTY_VALUE, 0.0);

   PlotIndexSetInteger(0, PLOT_LINE_COLOR, InpColorUp);
   PlotIndexSetInteger(1, PLOT_LINE_COLOR, InpColorDown);
   PlotIndexSetInteger(2, PLOT_ARROW, 233);       // Wingdings up arrow
   PlotIndexSetInteger(2, PLOT_LINE_COLOR, InpColorBuy);
   PlotIndexSetInteger(3, PLOT_ARROW, 234);       // Wingdings down arrow
   PlotIndexSetInteger(3, PLOT_LINE_COLOR, InpColorSell);

   g_corner = InpPanelCorner;
   // 1 pip = 10 points, except on 4-digit symbols where 1 pip = 1 point.
   // (XAUUSD: _Point 0.01 -> pip 0.10, so ATR ~$9.9 shows as 99 pips.)
   g_pip = (_Digits == 4) ? _Point : _Point * 10.0;

   if(InpATRPeriod < 2)
   {
      Print("ECT Sniper: InpATRPeriod must be >= 2");
      return(INIT_PARAMETERS_INCORRECT);
   }
   if(InpHistoryBars < 10)
   {
      Print("ECT Sniper: InpHistoryBars must be >= 10");
      return(INIT_PARAMETERS_INCORRECT);
   }
   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Custom indicator deinitialization function                       |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   ObjectsDeleteAll(0, "SNPR_");
   ChartRedraw();
}

//+------------------------------------------------------------------+
//| Custom indicator calculation function                            |
//| NOTE: prev_calculated / tick_volume / volume / spread[] are not   |
//| used - the whole (small) history is recomputed on every call so   |
//| the panel and statistics are always consistent. Signals are read  |
//| ONLY from closed bars (index <= rates_total-2), never bar [0].    |
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
{
   if(rates_total <= InpATRPeriod + 5)
      return(0);

   int n = rates_total;
   int lastClosed = n - 2;   // last CLOSED bar (never the forming bar [0])

   double tr[];
   double atr[];
   double ht[];
   int    trend[];
   ArrayResize(tr, n);
   ArrayResize(atr, n);
   ArrayResize(ht, n);
   ArrayResize(trend, n);
   ArrayInitialize(tr, 0.0);
   ArrayInitialize(atr, 0.0);
   ArrayInitialize(ht, 0.0);
   ArrayInitialize(trend, 0);

   //--- Wilder ATR from the price series (no iATR handle needed)
   for(int i = 1; i < n; i++)
   {
      double r1 = high[i] - low[i];
      double r2 = MathAbs(high[i] - close[i - 1]);
      double r3 = MathAbs(low[i] - close[i - 1]);
      tr[i] = MathMax(r1, MathMax(r2, r3));
   }
   tr[0] = high[0] - low[0];
   double sum = 0.0;
   for(int i = 1; i <= InpATRPeriod; i++)
      sum += tr[i];
   atr[InpATRPeriod] = sum / InpATRPeriod;
   for(int i = 0; i < InpATRPeriod; i++)
      atr[i] = atr[InpATRPeriod];
   for(int i = InpATRPeriod + 1; i < n; i++)
      atr[i] = (atr[i - 1] * (InpATRPeriod - 1) + tr[i]) / InpATRPeriod;

   //--- HalfTrend:
   //    up   = high - ATR * amplitude   (trailing support in uptrend)
   //    down = low  + ATR * amplitude   (trailing resistance in downtrend)
   //    In an uptrend the line only moves up (max); in a downtrend it
   //    only moves down (min). A close through the line flips the trend.
   int start = MathMax(InpATRPeriod, 1);
   for(int i = start; i < n; i++)
   {
      double up   = high[i] - atr[i] * InpAmplitude;
      double down = low[i]  + atr[i] * InpAmplitude;
      if(i == start)
      {
         trend[i] = (close[i] >= open[i]) ? 1 : -1;
         ht[i]    = (trend[i] == 1) ? up : down;
      }
      else if(trend[i - 1] == 1)
      {
         ht[i] = MathMax(up, ht[i - 1]);
         if(close[i] < ht[i])
         {
            trend[i] = -1;
            ht[i]    = down;
         }
         else
            trend[i] = 1;
      }
      else
      {
         ht[i] = MathMin(down, ht[i - 1]);
         if(close[i] > ht[i])
         {
            trend[i] = 1;
            ht[i]    = up;
         }
         else
            trend[i] = -1;
      }
   }

   //--- indicator buffers: clear, then fill.
   //    The HalfTrend line is drawn on every bar (it is just a value,
   //    not a signal). Arrows are set ONLY on closed-bar flips.
   for(int i = 0; i < n; i++)
   {
      g_bufUp[i]   = 0.0;
      g_bufDown[i] = 0.0;
      g_bufBuy[i]  = 0.0;
      g_bufSell[i] = 0.0;
   }
   for(int i = start; i < n; i++)
   {
      if(trend[i] == 1)
         g_bufUp[i] = ht[i];
      else if(trend[i] == -1)
         g_bufDown[i] = ht[i];
   }

   //--- flip signals on CLOSED bars only (NO REPAINT)
   g_sigBar = -1;
   g_sigDir = 0;
   for(int i = start + 1; i <= lastClosed; i++)
   {
      if(trend[i] != trend[i - 1] && trend[i - 1] != 0)
      {
         g_sigBar = i;
         g_sigDir = trend[i];
         if(InpShowArrows)
         {
            if(g_sigDir == 1)
               g_bufBuy[i] = low[i] - atr[i] * 0.5;
            else
               g_bufSell[i] = high[i] + atr[i] * 0.5;
         }
      }
   }

   //--- levels of the latest signal (direction-correct by construction)
   g_sigEntry = 0.0; g_sigSL = 0.0;
   g_sigTP1 = 0.0;   g_sigTP2 = 0.0; g_sigTP3 = 0.0;
   g_sigR = 0.0;
   if(g_sigBar > 0 && g_sigDir != 0)
   {
      g_sigEntry = close[g_sigBar];
      double rRaw = MathAbs(g_sigEntry - ht[g_sigBar]);
      g_sigR = MathMax(rRaw, atr[g_sigBar] * InpMinR_ATR);
      if(g_sigDir == 1)   // BUY: SL below entry, TPs above
      {
         g_sigSL  = g_sigEntry - g_sigR;
         g_sigTP1 = g_sigEntry + g_sigR * InpTP1Mult;
         g_sigTP2 = g_sigEntry + g_sigR * InpTP2Mult;
         g_sigTP3 = g_sigEntry + g_sigR * InpTP3Mult;
      }
      else                // SELL: SL above entry, TPs below
      {
         g_sigSL  = g_sigEntry + g_sigR;
         g_sigTP1 = g_sigEntry - g_sigR * InpTP1Mult;
         g_sigTP2 = g_sigEntry - g_sigR * InpTP2Mult;
         g_sigTP3 = g_sigEntry - g_sigR * InpTP3Mult;
      }
   }

   //--- statistics: replay every flip in the history window.
   //    For each signal, walk forward bar by bar (closed bars only):
   //    SL hit -> loss of -R; TP3 hit -> win of +R*TP3Mult; an opposite
   //    flip closes the trade at that bar's close. TP1/TP2 are counted
   //    as "reached" if touched before the SL. One bar touching both
   //    SL and TP counts as SL (conservative). A signal still open at
   //    the last closed bar adds no P/L yet.
   g_totalSig = 0; g_tp1Hit = 0; g_tp2Hit = 0; g_tp3Hit = 0;
   g_totalPips = 0.0; g_closedCount = 0;
   g_lastResultPips = 0.0; g_lastResultClosed = false;
   int histStart = MathMax(start + 1, lastClosed - InpHistoryBars + 1);
   for(int i = histStart; i <= lastClosed; i++)
   {
      if(trend[i] == trend[i - 1] || trend[i - 1] == 0)
         continue;
      int dir = trend[i];
      double entry = close[i];
      double r = MathMax(MathAbs(entry - ht[i]), atr[i] * InpMinR_ATR);
      double sl = (dir == 1) ? entry - r : entry + r;
      double t1 = (dir == 1) ? entry + r * InpTP1Mult : entry - r * InpTP1Mult;
      double t2 = (dir == 1) ? entry + r * InpTP2Mult : entry - r * InpTP2Mult;
      double t3 = (dir == 1) ? entry + r * InpTP3Mult : entry - r * InpTP3Mult;

      g_totalSig++;
      bool got1 = false, got2 = false, got3 = false;
      bool closed = false;
      double outcome = 0.0;
      for(int j = i + 1; j <= lastClosed; j++)
      {
         if(dir == 1)
         {
            if(low[j] <= sl)
            {
               outcome = -r / g_pip;
               closed = true;
               break;
            }
            if(high[j] >= t1) got1 = true;
            if(high[j] >= t2) got2 = true;
            if(high[j] >= t3)
            {
               got1 = true; got2 = true; got3 = true;
               outcome = r * InpTP3Mult / g_pip;
               closed = true;
               break;
            }
         }
         else
         {
            if(high[j] >= sl)
            {
               outcome = -r / g_pip;
               closed = true;
               break;
            }
            if(low[j] <= t1) got1 = true;
            if(low[j] <= t2) got2 = true;
            if(low[j] <= t3)
            {
               got1 = true; got2 = true; got3 = true;
               outcome = r * InpTP3Mult / g_pip;
               closed = true;
               break;
            }
         }
         if(trend[j] != trend[j - 1])
         {
            outcome = (close[j] - entry) * dir / g_pip;
            closed = true;
            break;
         }
      }
      if(got1) g_tp1Hit++;
      if(got2) g_tp2Hit++;
      if(got3) g_tp3Hit++;
      if(closed)
      {
         g_totalPips += outcome;
         g_closedCount++;
      }
      if(i == g_sigBar)
      {
         if(closed)
         {
            g_lastResultPips = outcome;
            g_lastResultClosed = true;
         }
         else
         {
            // latest signal still running: show floating pips
            g_lastResultPips = (close[lastClosed] - entry) * dir / g_pip;
            g_lastResultClosed = false;
         }
      }
   }

   // Latest signal older than the statistics window: no replay ran for
   // it, so show its floating result directly instead of +0.0.
   if(g_sigBar > 0 && g_sigBar < histStart)
   {
      g_lastResultPips = (close[lastClosed] - g_sigEntry) * g_sigDir / g_pip;
      g_lastResultClosed = false;
   }

   //--- market snapshot from the last closed bar
   g_curTrend = trend[lastClosed];   g_curHT = ht[lastClosed];
   g_curATR = atr[lastClosed];
   int effBars = 0, effOk = 0;
   for(int i = histStart; i <= lastClosed; i++)
   {
      effBars++;
      if((trend[i] == 1 && close[i] >= ht[i]) ||
         (trend[i] == -1 && close[i] <= ht[i]))
         effOk++;
   }
   g_effPct = (effBars > 0) ? 100.0 * effOk / effBars : 0.0;

   //--- alert once per new closed-bar signal (only when it just closed)
   if(InpAlertSignal && g_sigBar == lastClosed && g_sigBar != g_lastAlertBar && g_sigBar > 0)
   {
      g_lastAlertBar = g_sigBar;
      string msg = StringFormat("ECT Sniper %s %s: %s @ %s  SL %s  TP1 %s",
                                _Symbol, TFName(), (g_sigDir == 1 ? "BUY" : "SELL"),
                                DoubleToString(g_sigEntry, _Digits),
                                DoubleToString(g_sigSL, _Digits),
                                DoubleToString(g_sigTP1, _Digits));
      Alert(msg);
      if(InpPushSignal)
         SendNotification(msg);
   }

   UpdatePanel(time);
   return(rates_total);
}
//+------------------------------------------------------------------+
