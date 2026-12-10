//+------------------------------------------------------------------+
//|                    EnigmaMartiHedge_EA_v3_research.mq5           |
//|  E.C.T Terminal — RISET strategi user 2026-12-11                 |
//|  Martingale maks 2 layer + hedge 1 layer + exit floating minus   |
//|  > 3 jam. Logic: EMA, ATR, Liquidity, SNR, FMC.                  |
//|                                                                  |
//|  STATUS: RISET SAJA. BELUM lulus backtest, DILARANG live.        |
//|  EA live v1.31 TIDAK disentuh file ini.                          |
//|                                                                  |
//|  CATATAN JUJUR RISIKO:                                           |
//|  - Martingale memperbesar lot saat harga melawan. Layer 2 = 2x   |
//|    lot layer 1. Di tren kuat emas, floating minus membesar       |
//|    lebih cepat daripada entry tunggal.                           |
//|  - Hedge TIDAK menghapus kerugian: hedge mengunci floating       |
//|    minus (ditambah spread/swap/margin ekstra), hanya menahan     |
//|    supaya tidak membesar selama hedge terbuka.                   |
//|  - Karena itu ada batas rugi keras basket (% equity) + exit      |
//|    paksa floating minus > 3 jam + daily loss limit. Tanpa itu    |
//|    strategi ini bisa menghabiskan akun cent kecil.               |
//|  - FMC ditafsirkan sebagai konfirmasi momentum candle +          |
//|    pergeseran struktur (market structure shift) di bar tertutup. |
//|    Bila maksud user lain, definisi ini wajib diganti & diuji     |
//|    ulang dari nol.                                               |
//|                                                                  |
//|  Gerbang lulus (dikunci sebelum hasil): PF > 1,3 dan DD < 15%   |
//|  di OOS Jan-Mei 2026 DAN in-sample Jun-Des 2026, real ticks.     |
//+------------------------------------------------------------------+
#property copyright "E.C.T Terminal — Enigma Circle Trade"
#property version   "3.00"
#property strict

input group "=== Simbol & lot ==="
input string InpSymbol          = "XAUUSDc"; // Simbol (emas cent)
input double InpBaseLot         = 0.01;      // Lot layer 1 (tetap 0,01 selama riset)
input double InpMartiMultiplier = 2.0;       // Pengali lot layer 2 (martingale)
input int    InpMaxLayers       = 2;         // Maks layer searah (user: 2, jangan dinaikkan)
input double InpHedgeLotRatio   = 0.5;       // Lot hedge = rasio x total lot utama
input ulong  InpMagic           = 20261211;  // Magic unik riset v3
input int    InpDeviationPoints = 30;        // Deviasi eksekusi maks (points)
input int    InpSpreadCapPoints = 600;       // Batas spread XAUUSDc (points)

input group "=== Batas rugi keras (wajib) ==="
input double InpBasketStopPct   = 2.5;       // Tutup SEMUA bila floating basket <= -% equity ini
input double InpBasketTargetPct = 0.7;       // Tutup SEMUA bila profit basket >= +% equity ini
input double InpDailyLossPct    = 3.0;       // Daily loss limit (% equity awal hari)
input int    InpMaxBasketsDay   = 3;         // Maks basket per hari
input double InpMaxFloatingHours= 3.0;       // Exit semua bila floating minus lebih dari jam ini
input double InpEmergencySLAtr  = 4.0;       // SL darurat per posisi (x ATR M15), tidak pernah nol
input double InpMinMarginLevel  = 300.0;     // Margin level minimum entry/layer/hedge baru

input group "=== Pemicu layer 2 & hedge ==="
input double InpLayer2AtrDist   = 0.8;       // Layer 2 bila harga melawan >= x ATR dari layer 1
input double InpHedgeAtrDist    = 1.6;       // Hedge bila harga melawan >= x ATR dari harga rata-rata
input double InpHedgeLossPct    = 1.2;       // Atau hedge bila floating <= -% equity ini

input group "=== Sesi & blackout ==="
input int    InpSessionStartWIB = 16;        // Mulai sesi WIB
input int    InpSessionEndWIB   = 5;         // Akhir sesi WIB (lewat tengah malam)
input int    InpServerGMTOffset  = 0;        // Offset server vs GMT (Exness UTC+0 terverifikasi)
input datetime InpBlackoutUntil = 0;         // Veto entry/layer/hedge baru sampai waktu server ini
input bool   InpStartEnabled    = false;     // true hanya untuk backtest

input group "=== Logic EMA/ATR/Liquidity/SNR/FMC ==="
input int    InpEmaFast         = 21;        // EMA cepat M5
input int    InpEmaSlow         = 50;        // EMA lambat M15 (bias)
input int    InpAtrPeriod       = 14;        // Periode ATR M15
input double InpAtrMinRatio     = 0.6;       // ATR min vs rata-rata 50 bar
input double InpAtrMaxRatio     = 1.8;       // ATR maks vs rata-rata 50 bar
input int    InpSwingLookback   = 20;        // Bar M5 untuk swing SNR/liquidity
input double InpSnrZoneAtr      = 0.35;      // Jarak maks ke zona SNR (x ATR)
input int    InpMinScore        = 4;         // Skor minimum dari 5 komponen

//--- state
int      g_emaFastH = INVALID_HANDLE;
int      g_emaSlowH = INVALID_HANDLE;
int      g_atrH     = INVALID_HANDLE;
datetime g_lastBar  = 0;
datetime g_cooldownUntil = 0;
int      g_dayKey   = -1;
int      g_basketsToday = 0;
double   g_dayStartEquity = 0;
bool     g_hedgeUsedThisBasket = false;

struct BasketInfo
{
   int      mainCount;      // posisi searah basket
   int      hedgeCount;     // posisi hedge (berlawanan)
   int      dir;            // +1 buy, -1 sell, 0 kosong
   double   mainLot;
   double   hedgeLot;
   double   profit;         // floating semua posisi magic ini
   double   avgMainPrice;   // harga rata-rata tertimbang layer utama
   datetime firstOpen;     // waktu layer pertama
};

datetime ServerToWIB(datetime t) { return t + (7 - InpServerGMTOffset) * 3600; }

bool InSession(datetime serverTime)
{
   MqlDateTime w; TimeToStruct(ServerToWIB(serverTime), w);
   if(w.day_of_week == 0) return false;                    // Minggu WIB tutup
   if(InpSessionStartWIB < InpSessionEndWIB)
      return (w.hour >= InpSessionStartWIB && w.hour < InpSessionEndWIB);
   return (w.hour >= InpSessionStartWIB || w.hour < InpSessionEndWIB);
}

int DayKeyWIB(datetime serverTime)
{
   MqlDateTime w; TimeToStruct(ServerToWIB(serverTime), w);
   return w.year * 10000 + w.mon * 100 + w.day;
}

bool IndValue(int handle, int shift, double &value)
{
   double buf[];
   if(CopyBuffer(handle, 0, shift, 1, buf) != 1) return false;
   value = buf[0];
   return (value != EMPTY_VALUE && value > 0);
}

double NormalizeLot(double lot)
{
   double mn = SymbolInfoDouble(InpSymbol, SYMBOL_VOLUME_MIN);
   double mx = SymbolInfoDouble(InpSymbol, SYMBOL_VOLUME_MAX);
   double st = SymbolInfoDouble(InpSymbol, SYMBOL_VOLUME_STEP);
   if(st <= 0) st = 0.01;
   lot = MathFloor(lot / st) * st;
   lot = MathMax(mn, MathMin(mx, lot));
   return NormalizeDouble(lot, 2);
}

void ScanBasket(BasketInfo &b)
{
   b.mainCount = 0; b.hedgeCount = 0; b.dir = 0;
   b.mainLot = 0; b.hedgeLot = 0; b.profit = 0;
   b.avgMainPrice = 0; b.firstOpen = 0;
   double weighted = 0;
   // arah basket = arah posisi paling awal
   datetime earliest = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) != InpSymbol) continue;
      if((ulong)PositionGetInteger(POSITION_MAGIC) != InpMagic) continue;
      datetime ot = (datetime)PositionGetInteger(POSITION_TIME);
      if(earliest == 0 || ot < earliest)
      {
         earliest = ot;
         b.dir = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ? 1 : -1;
         b.firstOpen = ot;
      }
   }
   if(b.dir == 0) return;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) != InpSymbol) continue;
      if((ulong)PositionGetInteger(POSITION_MAGIC) != InpMagic) continue;
      int pdir = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ? 1 : -1;
      double vol = PositionGetDouble(POSITION_VOLUME);
      b.profit += PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP);
      if(pdir == b.dir)
      {
         b.mainCount++; b.mainLot += vol;
         weighted += vol * PositionGetDouble(POSITION_PRICE_OPEN);
      }
      else { b.hedgeCount++; b.hedgeLot += vol; }
   }
   if(b.mainLot > 0) b.avgMainPrice = weighted / b.mainLot;
}

bool CloseAllBasket(string reason)
{
   bool ok = true;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) != InpSymbol) continue;
      if((ulong)PositionGetInteger(POSITION_MAGIC) != InpMagic) continue;
      MqlTradeRequest req; MqlTradeResult res;
      ZeroMemory(req); ZeroMemory(res);
      req.action = TRADE_ACTION_DEAL;
      req.position = ticket;
      req.symbol = InpSymbol;
      req.volume = PositionGetDouble(POSITION_VOLUME);
      long type = PositionGetInteger(POSITION_TYPE);
      req.type = (type == POSITION_TYPE_BUY) ? ORDER_TYPE_SELL : ORDER_TYPE_BUY;
      req.price = (type == POSITION_TYPE_BUY)
                  ? SymbolInfoDouble(InpSymbol, SYMBOL_BID)
                  : SymbolInfoDouble(InpSymbol, SYMBOL_ASK);
      req.deviation = InpDeviationPoints;
      req.magic = InpMagic;
      req.comment = "v3 exit: " + reason;
      if(!OrderSend(req, res) || (res.retcode != TRADE_RETCODE_DONE &&
                                  res.retcode != TRADE_RETCODE_DONE_PARTIAL))
      {
         Print("v3 GAGAL tutup ticket ", ticket, " retcode ", res.retcode);
         ok = false;
      }
   }
   if(ok) { g_hedgeUsedThisBasket = false; Print("v3 basket ditutup: ", reason); }
   return ok;
}

bool SendDeal(int dir, double lot, double atr, string comment)
{
   if(TimeCurrent() < g_cooldownUntil) return false;
   double ask = SymbolInfoDouble(InpSymbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(InpSymbol, SYMBOL_BID);
   if(ask <= 0 || bid <= 0) return false;
   double point = SymbolInfoDouble(InpSymbol, SYMBOL_POINT);
   if(point > 0 && (ask - bid) / point > InpSpreadCapPoints)
   {
      Print("v3 skip: spread ", DoubleToString((ask-bid)/point,0), " > cap");
      return false;
   }
   double marginLevel = AccountInfoDouble(ACCOUNT_MARGIN_LEVEL);
   if(AccountInfoDouble(ACCOUNT_MARGIN) > 0 && marginLevel < InpMinMarginLevel)
   {
      Print("v3 skip: margin level ", DoubleToString(marginLevel,0), "%");
      return false;
   }
   double slDist = InpEmergencySLAtr * atr;
   double stops = SymbolInfoInteger(InpSymbol, SYMBOL_TRADE_STOPS_LEVEL) * point;
   if(slDist <= stops) slDist = stops + 10 * point;
   for(int attempt = 0; attempt < 3; attempt++)
   {
      ask = SymbolInfoDouble(InpSymbol, SYMBOL_ASK);
      bid = SymbolInfoDouble(InpSymbol, SYMBOL_BID);
      MqlTradeRequest req; MqlTradeResult res;
      ZeroMemory(req); ZeroMemory(res);
      req.action = TRADE_ACTION_DEAL;
      req.symbol = InpSymbol;
      req.volume = NormalizeLot(lot);
      req.type = (dir > 0) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
      req.price = (dir > 0) ? ask : bid;
      req.sl = (dir > 0) ? req.price - slDist : req.price + slDist;
      req.tp = 0; // TP basket berbasis % equity, bukan per posisi
      req.deviation = InpDeviationPoints;
      req.magic = InpMagic;
      req.comment = comment;
      if(OrderSend(req, res) &&
         (res.retcode == TRADE_RETCODE_DONE || res.retcode == TRADE_RETCODE_DONE_PARTIAL))
      {
         Print("v3 entry ", comment, " lot ", DoubleToString(req.volume,2),
               " harga ", DoubleToString(req.price,3));
         return true;
      }
      Print("v3 OrderSend gagal retcode ", res.retcode, " percobaan ", attempt+1);
      if(res.retcode != TRADE_RETCODE_REQUOTE && res.retcode != TRADE_RETCODE_PRICE_CHANGED)
         break;
   }
   g_cooldownUntil = TimeCurrent() + 60;
   return false;
}

//--- Skor 5 komponen dari bar TERTUTUP (anti repaint/look-ahead).
//--- Mengembalikan arah +1/-1/0 dan skor.
int SignalScore(double atr, int &score, string &detail)
{
   score = 0; detail = "";
   double emaFast, emaSlow, closeM5;
   if(!IndValue(g_emaFastH, 1, emaFast)) return 0;
   if(!IndValue(g_emaSlowH, 1, emaSlow)) return 0;
   closeM5 = iClose(InpSymbol, PERIOD_M5, 1);
   if(closeM5 <= 0) return 0;
   int dir = (emaSlow > 0 && closeM5 > emaSlow) ? 1 : -1;

   // 1) EMA: bias M15 + EMA cepat M5 searah
   if((dir > 0 && emaFast > emaSlow) || (dir < 0 && emaFast < emaSlow))
   { score++; detail += "EMA "; }

   // 2) ATR: volatilitas normal (bukan mati, bukan meledak)
   double atrBuf[];
   if(CopyBuffer(g_atrH, 0, 1, 50, atrBuf) == 50)
   {
      double sum = 0; for(int i = 0; i < 50; i++) sum += atrBuf[i];
      double avg = sum / 50.0;
      if(avg > 0 && atr >= InpAtrMinRatio * avg && atr <= InpAtrMaxRatio * avg)
      { score++; detail += "ATR "; }
   }

   // data swing M5 bar tertutup
   int n = InpSwingLookback;
   double highs[], lows[], closes[], opens[];
   if(CopyHigh(InpSymbol, PERIOD_M5, 1, n, highs) != n) return 0;
   if(CopyLow(InpSymbol, PERIOD_M5, 1, n, lows) != n) return 0;
   if(CopyClose(InpSymbol, PERIOD_M5, 1, n, closes) != n) return 0;
   if(CopyOpen(InpSymbol, PERIOD_M5, 1, n, opens) != n) return 0;
   // array seri: indeks n-1 = bar tertutup terakhir, 0 = paling lama
   double swingHigh = highs[0], swingLow = lows[0];
   for(int i = 1; i < n - 1; i++)
   {
      swingHigh = MathMax(swingHigh, highs[i]);
      swingLow  = MathMin(swingLow, lows[i]);
   }
   double lastHigh = highs[n-1], lastLow = lows[n-1];
   double lastClose = closes[n-1], lastOpen = opens[n-1];

   // 3) Liquidity: sweep swing lalu close kembali ke dalam (rejection)
   if(dir > 0 && lastLow < swingLow && lastClose > swingLow)
   { score++; detail += "LIQ "; }
   if(dir < 0 && lastHigh > swingHigh && lastClose < swingHigh)
   { score++; detail += "LIQ "; }

   // 4) SNR: harga dekat zona support (buy) / resistance (sell)
   if(dir > 0 && MathAbs(lastClose - swingLow) <= InpSnrZoneAtr * atr)
   { score++; detail += "SNR "; }
   if(dir < 0 && MathAbs(lastClose - swingHigh) <= InpSnrZoneAtr * atr)
   { score++; detail += "SNR "; }

   // 5) FMC: candle momentum searah + close menembus high/low bar sebelumnya
   double body = MathAbs(lastClose - lastOpen);
   if(dir > 0 && lastClose > lastOpen && body >= 0.4 * atr && lastClose > highs[n-2])
   { score++; detail += "FMC "; }
   if(dir < 0 && lastClose < lastOpen && body >= 0.4 * atr && lastClose < lows[n-2])
   { score++; detail += "FMC "; }

   return dir;
}

void RefreshDay()
{
   int key = DayKeyWIB(TimeCurrent());
   if(key == g_dayKey) return;
   g_dayKey = key;
   g_basketsToday = 0;
   g_dayStartEquity = AccountInfoDouble(ACCOUNT_EQUITY);
   // hitung basket hari ini dari history (restart tidak mereset batas)
   datetime wibMidnight = ServerToWIB(TimeCurrent());
   MqlDateTime w; TimeToStruct(wibMidnight, w);
   w.hour = 0; w.min = 0; w.sec = 0;
   datetime fromServer = StructToTime(w) - (7 - InpServerGMTOffset) * 3600;
   if(HistorySelect(fromServer, TimeCurrent()))
   {
      for(int i = HistoryDealsTotal() - 1; i >= 0; i--)
      {
         ulong deal = HistoryDealGetTicket(i);
         if(deal == 0) continue;
         if((ulong)HistoryDealGetInteger(deal, DEAL_MAGIC) != InpMagic) continue;
         if(HistoryDealGetString(deal, DEAL_SYMBOL) != InpSymbol) continue;
         string c = HistoryDealGetString(deal, DEAL_COMMENT);
         if(StringFind(c, "v3 layer1") >= 0) g_basketsToday++;
      }
   }
}

int OnInit()
{
   if(InpMaxLayers > 2)
   {
      Print("v3 DITOLAK: InpMaxLayers > 2 melanggar desain user (maks 2 layer)");
      return INIT_PARAMETERS_INCORRECT;
   }
   g_emaFastH = iMA(InpSymbol, PERIOD_M5, InpEmaFast, 0, MODE_EMA, PRICE_CLOSE);
   g_emaSlowH = iMA(InpSymbol, PERIOD_M15, InpEmaSlow, 0, MODE_EMA, PRICE_CLOSE);
   g_atrH = iATR(InpSymbol, PERIOD_M15, InpAtrPeriod);
   if(g_emaFastH == INVALID_HANDLE || g_emaSlowH == INVALID_HANDLE || g_atrH == INVALID_HANDLE)
      return INIT_FAILED;
   RefreshDay();
   Print("v3 riset marti/hedge init. StartEnabled=", InpStartEnabled,
         " — RISET, bukan live.");
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   if(g_emaFastH != INVALID_HANDLE) IndicatorRelease(g_emaFastH);
   if(g_emaSlowH != INVALID_HANDLE) IndicatorRelease(g_emaSlowH);
   if(g_atrH != INVALID_HANDLE) IndicatorRelease(g_atrH);
}

void OnTick()
{
   if(!InpStartEnabled) return;
   if(!TerminalInfoInteger(TERMINAL_CONNECTED)) return;
   if(!AccountInfoInteger(ACCOUNT_TRADE_ALLOWED)) return;
   RefreshDay();

   double equity = AccountInfoDouble(ACCOUNT_EQUITY);
   double atr;
   if(!IndValue(g_atrH, 1, atr)) return;

   BasketInfo b; ScanBasket(b);

   //--- kelola basket terbuka: batas keras SELALU jalan, walau blackout/sesi tutup
   if(b.dir != 0)
   {
      double profitPct = (equity > 0) ? b.profit / equity * 100.0 : 0;
      double ageHours = (double)(TimeCurrent() - b.firstOpen) / 3600.0;
      if(profitPct <= -InpBasketStopPct)
      { CloseAllBasket("batas rugi keras basket"); return; }
      if(profitPct >= InpBasketTargetPct)
      { CloseAllBasket("target basket tercapai"); return; }
      if(b.profit < 0 && ageHours > InpMaxFloatingHours)
      { CloseAllBasket("floating minus > 3 jam"); return; }
      // posisi tanpa SL = tutup demi keamanan
      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0) continue;
         if(PositionGetString(POSITION_SYMBOL) != InpSymbol) continue;
         if((ulong)PositionGetInteger(POSITION_MAGIC) != InpMagic) continue;
         if(PositionGetDouble(POSITION_SL) <= 0)
         { CloseAllBasket("posisi tanpa SL"); return; }
      }
   }

   //--- entry/layer/hedge baru: wajib sesi + bukan blackout
   if(!InSession(TimeCurrent())) return;
   if(InpBlackoutUntil > 0 && TimeCurrent() < InpBlackoutUntil) return;
   if(g_dayStartEquity > 0 &&
      equity <= g_dayStartEquity * (1.0 - InpDailyLossPct / 100.0))
      return; // daily loss kena, berhenti hari ini

   double bid = SymbolInfoDouble(InpSymbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(InpSymbol, SYMBOL_ASK);
   if(bid <= 0 || ask <= 0) return;
   double mid = (bid + ask) / 2.0;

   if(b.dir != 0)
   {
      double adverse = (b.dir > 0) ? (b.avgMainPrice - mid) : (mid - b.avgMainPrice);
      double profitPct = (equity > 0) ? b.profit / equity * 100.0 : 0;
      // layer 2 (martingale, maks 2 layer total)
      if(b.mainCount < InpMaxLayers && b.hedgeCount == 0 &&
         adverse >= InpLayer2AtrDist * atr)
      {
         int score; string detail;
         int dir = SignalScore(atr, score, detail);
         if(dir == b.dir && score >= InpMinScore)
            SendDeal(b.dir, InpBaseLot * InpMartiMultiplier, atr, "v3 layer2 marti");
         return;
      }
      // hedge 1 layer penahan floating minus
      if(b.hedgeCount == 0 && !g_hedgeUsedThisBasket &&
         (adverse >= InpHedgeAtrDist * atr || profitPct <= -InpHedgeLossPct))
      {
         double hedgeLot = NormalizeLot(b.mainLot * InpHedgeLotRatio);
         if(SendDeal(-b.dir, hedgeLot, atr, "v3 hedge"))
            g_hedgeUsedThisBasket = true;
         return;
      }
      return;
   }

   //--- basket kosong: cari entry layer 1 di bar M5 baru
   datetime barTime = iTime(InpSymbol, PERIOD_M5, 0);
   if(barTime == g_lastBar) return;
   g_lastBar = barTime;
   if(g_basketsToday >= InpMaxBasketsDay) return;
   int score; string detail;
   int dir = SignalScore(atr, score, detail);
   if(dir == 0 || score < InpMinScore) return;
   if(SendDeal(dir, InpBaseLot, atr, "v3 layer1"))
   {
      g_basketsToday++;
      g_hedgeUsedThisBasket = false;
   }
}
//+------------------------------------------------------------------+
