//+------------------------------------------------------------------+
//|                                  EnigmaSMC_EA_v2_research.mq5    |
//|  E.C.T Terminal — Robot EA v2 RISET (multi-pair scanner)         |
//|  STATUS: RISET. BELUM lulus backtest, BELUM boleh live.           |
//|  EA live v1.31 TIDAK disentuh oleh file ini. Baseline hasil      |
//|  backtest v1.31 (XAUUSD saja) TIDAK berlaku untuk versi ini —    |
//|  versi ini wajib membuktikan dirinya sendiri dari nol.           |
//|                                                                  |
//|  Mandat user 2026-12-10: EA profesional, prioritas kelangsungan  |
//|  akun > konsistensi > profit. DILARANG martingale, grid tanpa    |
//|  batas, averaging down, trade tanpa Stop Loss. TIDAK menjanjikan |
//|  profit harian. Gerbang lulus (dikunci sebelum hasil dilihat):   |
//|  profit factor > 1,3 dan max drawdown < 15% di backtest real    |
//|  ticks, di periode in-sample DAN out-of-sample.                  |
//|                                                                  |
//|  DESAIN: satu EA memindai 4 simbol cent (XAUUSDc, XAGUSDc,       |
//|  GBPUSDc, USDJPYc). Entry M5, bias M15. Maksimal SATU posisi     |
//|  total di semua pair — pair yang setup-nya lolos lebih dulu      |
//|  yang entry, pair lain menunggu posisi tutup. Lot tetap 0,01     |
//|  dan risiko uang per trade dibatasi maks 1% equity (dihitung     |
//|  dari jarak SL + tick value broker; bila lot minimum saja sudah  |
//|  melebihi 1%, trade DILEWATI, bukan dipaksa).                    |
//|                                                                  |
//|  CHECKLIST ENTRY (semua wajib terpenuhi, bar tertutup saja):     |
//|   1. Sesi 16:00-05:00 WIB dan bukan blackout berita.             |
//|   2. Spread simbol <= batas spread KHUSUS simbol itu.            |
//|   3. Bias M15 jelas (EMA50) dan Dow tidak melawan; Dow ranging   |
//|      menaikkan ambang skor +1.                                   |
//|   4. Skor confluence SMC >= ambang (default 6/8).                |
//|   5. ADX M15 >= 20 (bukan ranging) dan ATR dalam kisaran normal. |
//|   6. No-chase: harga belum lari > 0,5 ATR dari bar sinyal.       |
//|   7. Margin level + free margin cukup.                           |
//|   8. Belum kena daily loss 3% dan belum 3 trade hari ini.        |
//|   9. Tidak ada posisi terbuka milik magic ini di pair mana pun.  |
//|  SL/TP berbasis ATR, tidak pernah nol. Breakeven di +0,7R.       |
//|  Semua alasan skip dihitung per filter (untuk heartbeat nanti).  |
//+------------------------------------------------------------------+
#property copyright "E.C.T Terminal — Enigma Circle Trade"
#property version   "2.00"
#property strict

//--- Input: simbol yang dipindai (kosongkan / matikan untuk menonaktifkan)
input group "=== Simbol scanner ==="
input string InpSymbol1        = "XAUUSDc"; // Simbol 1 (emas cent)
input string InpSymbol2        = "XAGUSDc"; // Simbol 2 (perak cent)
input string InpSymbol3        = "GBPUSDc"; // Simbol 3 (GBPUSD cent)
input string InpSymbol4        = "USDJPYc"; // Simbol 4 (USDJPY cent)
input bool   InpEnableSymbol1  = true;      // Aktifkan simbol 1
input bool   InpEnableSymbol2  = true;      // Aktifkan simbol 2
input bool   InpEnableSymbol3  = true;      // Aktifkan simbol 3
input bool   InpEnableSymbol4  = true;      // Aktifkan simbol 4
//--- Batas spread PER SIMBOL dalam points. WAJIB diverifikasi di terminal
//--- broker sebelum backtest/live: points tiap simbol beda arti uangnya.
//--- USDJPY 3 digit BUKAN emas — batasnya kecil seperti forex.
input int    InpSpreadCap1     = 600;       // Batas spread simbol 1 (points)
input int    InpSpreadCap2     = 120;       // Batas spread simbol 2 (points) — verifikasi!
input int    InpSpreadCap3     = 30;        // Batas spread simbol 3 (points)
input int    InpSpreadCap4     = 30;        // Batas spread simbol 4 (points)

input group "=== Risiko (kelangsungan akun nomor satu) ==="
input double InpFixedLot       = 0.01;      // Lot tetap per trade
input double InpMaxRiskPercent = 1.0;       // Risiko uang maks per trade (% equity)
input double InpDailyLossPct   = 3.0;       // Daily loss limit (% equity awal hari) — EA berhenti hari itu
input int    InpMaxTradesDay   = 3;         // Maks trade per hari (semua pair; beda dari v1.31 yang 10)
input ulong  InpMagic          = 20261210;  // Magic number unik v2 riset (beda dari v1.31)
input double InpMinMarginLevel = 300.0;     // Margin level minimum (%) untuk entry baru
input int    InpDeviationPoints= 20;        // Deviasi harga maks saat eksekusi (points)

input group "=== Sesi & blackout ==="
input bool   InpUseSession     = true;      // Batasi jam trading
input int    InpSessionStartWIB= 16;        // Jam mulai sesi (WIB, 0-23)
input int    InpSessionEndWIB  = 5;         // Jam akhir sesi (WIB, 0-23, boleh lewat tengah malam)
input int    InpServerGMTOffset= 0;         // Offset jam server terhadap GMT (Exness terverifikasi UTC+0)
input bool   InpUseBlackout    = true;      // Blackout berita aktif
input datetime InpBlackoutUntil= 0;         // Entry baru dilarang sampai waktu server ini (0 = tidak ada)
input bool   InpFridayFlat     = false;     // Tutup posisi Jumat sebelum weekend
input int    InpFridayFlatWIB  = 23;        // Jam Jumat (WIB) tutup posisi bila InpFridayFlat

input group "=== Sinyal SMC / Supply-Demand / ATR ==="
input ENUM_TIMEFRAMES InpEntryTF = PERIOD_M5;   // Timeframe entry
input ENUM_TIMEFRAMES InpBiasTF  = PERIOD_M15;  // Timeframe bias
input int    InpMinScore       = 6;         // Skor confluence minimum (dari 8)
input int    InpEMAPeriod      = 50;        // Periode EMA bias
input int    InpATRPeriod      = 14;        // Periode ATR entry TF
input int    InpADXPeriod      = 14;        // Periode ADX bias TF
input int    InpMinADX         = 20;        // ADX minimum (di bawah = ranging, skip)
input double InpATRMinRatio    = 0.6;       // ATR / rata-rata ATR minimum (pasar mati)
input double InpATRMaxRatio    = 1.8;       // ATR / rata-rata ATR maksimum (pasar meledak)
input int    InpATRSMAPeriod   = 50;        // Bar untuk rata-rata ATR
input double InpMaxChaseATR    = 0.5;       // No-chase: jarak maks dari close bar sinyal (x ATR)
input int    InpSwingLookback  = 20;        // Bar tertutup untuk swing BOS/sweep
input int    InpProfileBars    = 100;       // Bar untuk POC volume profile sederhana
input double InpPocTolATR      = 0.5;       // Toleransi dekat POC (x ATR)
input int    InpZoneLookback   = 60;        // Bar untuk mencari zona supply/demand
input double InpZoneBaseATR    = 0.6;       // Range base maks zona (x ATR)
input double InpZoneMoveATR    = 1.0;       // Gerakan menjauh min dari zona (x ATR)
input double InpZoneTolATR     = 0.2;       // Toleransi harga di dalam zona (x ATR)
input int    InpCrtLookback    = 10;        // Bar untuk candle acuan CRT

input group "=== SL / TP / manajemen posisi ==="
input double InpSLAtrMult      = 0.7;       // Jarak SL dasar (x ATR)
input double InpSLAtrCap       = 1.5;       // Batas jarak SL (x ATR)
input double InpRRMult         = 1.43;      // TP = jarak SL x RR
input bool   InpUseBreakeven   = true;      // Geser SL ke breakeven
input double InpBreakevenR     = 0.7;       // Breakeven saat profit >= R ini
input int    InpOrderRetry     = 3;         // Percobaan ulang maks saat requote/price changed
input int    InpCooldownSec    = 60;        // Cooldown setelah order gagal (detik)

input group "=== Keamanan start ==="
input bool   InpStartEnabled   = false;     // true HANYA untuk backtest; live mulai STOPPED

//--- Alasan skip: dihitung per filter, dilaporkan di dashboard/log.
enum ENUM_SKIP
{
   SKIP_SESI = 0,     // di luar sesi
   SKIP_BLACKOUT,     // blackout berita
   SKIP_SPREAD,       // spread melebihi batas simbol
   SKIP_BIAS,         // bias M15 tidak jelas / Dow melawan
   SKIP_SKOR,         // skor confluence kurang
   SKIP_ADX,          // ADX rendah (ranging)
   SKIP_ATR,          // ATR abnormal
   SKIP_NOCHASE,      // harga sudah lari
   SKIP_MARGIN,       // margin tidak cukup
   SKIP_RISIKO,       // risiko lot minimum > batas %
   SKIP_HARIAN,       // daily loss / maks trade harian
   SKIP_POSISI,       // sudah ada posisi terbuka
   SKIP_DATA,         // data bar/indikator belum cukup
   SKIP_TOTAL
};
string g_skipNames[SKIP_TOTAL] =
{
   "sesi","blackout","spread","bias/Dow","skor","ADX","ATR",
   "no-chase","margin","risiko>1%","batas harian","posisi terbuka","data kurang"
};

//--- State per simbol scanner
struct SymbolState
{
   string   name;
   int      spreadCap;
   bool     enabled;
   int      hATR;
   int      hEMA;
   int      hADX;
   datetime lastBarTime;   // bar entry TF terakhir yang sudah diproses (new-bar logic)
   long     skip[SKIP_TOTAL];
   int      lastScore;
   int      lastBias;
};
SymbolState g_sym[4];

//--- State harian & posisi
bool     g_enabled        = false;
int      g_currentDayWIB  = -1;
double   g_dayStartEquity = 0.0;
int      g_tradesToday    = 0;
bool     g_dailyStop      = false;
datetime g_cooldownUntil  = 0;
string   g_lastEvent      = "EA riset v2 dimuat — STOPPED (InpStartEnabled=false)";

//+------------------------------------------------------------------+
//| Util waktu: konversi jam server -> WIB                           |
//+------------------------------------------------------------------+
datetime ServerToWIB(datetime serverTime)
{
   // WIB = GMT+7; jam server = GMT + InpServerGMTOffset
   return serverTime + (7 - InpServerGMTOffset) * 3600;
}
bool InSessionWIB(datetime serverTime)
{
   MqlDateTime dt;
   TimeToStruct(ServerToWIB(serverTime), dt);
   if(dt.day_of_week == 0) return false;   // Minggu WIB: market tutup
   if(!InpUseSession) return true;
   int h = dt.hour;
   if(InpSessionStartWIB <= InpSessionEndWIB)
      return (h >= InpSessionStartWIB && h < InpSessionEndWIB);
   // sesi melewati tengah malam, mis. 16:00-05:00
   return (h >= InpSessionStartWIB || h < InpSessionEndWIB);
}
int DayKeyWIB(datetime serverTime)
{
   MqlDateTime dt;
   TimeToStruct(ServerToWIB(serverTime), dt);
   return dt.year * 10000 + dt.mon * 100 + dt.day;
}

//+------------------------------------------------------------------+
//| Data bar tertutup saja (shift >= 1) — anti repaint/look-ahead.   |
//| Array diisi sebagai seri: indeks 0 = bar tertutup terakhir.      |
//+------------------------------------------------------------------+
bool LoadClosedBars(string symbol, ENUM_TIMEFRAMES tf, int count,
                    double &open[], double &high[], double &low[],
                    double &close[], long &tickVol[])
{
   if(CopyOpen(symbol, tf, 1, count, open) < count)   return false;
   if(CopyHigh(symbol, tf, 1, count, high) < count)   return false;
   if(CopyLow(symbol, tf, 1, count, low) < count)     return false;
   if(CopyClose(symbol, tf, 1, count, close) < count) return false;
   if(CopyTickVolume(symbol, tf, 1, count, tickVol) < count) return false;
   ArraySetAsSeries(open, true);
   ArraySetAsSeries(high, true);
   ArraySetAsSeries(low, true);
   ArraySetAsSeries(close, true);
   ArraySetAsSeries(tickVol, true);
   return true;
}
bool IndValue(int handle, int buffer, int shift, double &value)
{
   double buf[];
   if(CopyBuffer(handle, buffer, shift, 1, buf) < 1) return false;
   value = buf[0];
   return (value != EMPTY_VALUE && MathIsValidNumber(value));
}

//+------------------------------------------------------------------+
//| Bias M15: EMA50 + struktur Dow sederhana dari swing fraktal.     |
//| Hasil: +1 bullish, -1 bearish, 0 tidak jelas. Dow melawan bias   |
//| EMA = veto (0). Dow ranging ditandai lewat dowRange.             |
//+------------------------------------------------------------------+
int BiasDirection(SymbolState &s, bool &dowRange)
{
   dowRange = false;
   double ema;
   if(!IndValue(s.hEMA, 0, 1, ema)) return 0;
   double o[], h[], l[], c[];
   long v[];
   int need = MathMax(InpSwingLookback, 30);
   if(!LoadClosedBars(s.name, InpBiasTF, need, o, h, l, c, v)) return 0;
   int emaDir = (c[0] > ema) ? 1 : (c[0] < ema) ? -1 : 0;
   if(emaDir == 0) return 0;
   // Dua swing high + dua swing low fraktal terakhir (2 bar tiap sisi,
   // hanya bar tertutup yang sudah terkonfirmasi).
   double sh[2], sl[2];
   int nsh = 0, nsl = 0;
   for(int i = 2; i < need - 2 && (nsh < 2 || nsl < 2); i++)
   {
      if(nsh < 2 && h[i] > h[i-1] && h[i] > h[i-2] && h[i] > h[i+1] && h[i] > h[i+2])
         sh[nsh++] = h[i];
      if(nsl < 2 && l[i] < l[i-1] && l[i] < l[i-2] && l[i] < l[i+1] && l[i] < l[i+2])
         sl[nsl++] = l[i];
   }
   if(nsh < 2 || nsl < 2) { dowRange = true; return emaDir; }
   // sh[0]/sl[0] = swing terbaru, sh[1]/sl[1] = sebelumnya
   bool hh = sh[0] > sh[1], hl = sl[0] > sl[1];
   bool lh = sh[0] < sh[1], ll = sl[0] < sl[1];
   int dow = 0;
   if(hh && hl) dow = 1;
   else if(lh && ll) dow = -1;
   else dowRange = true;
   if(dow != 0 && dow != emaDir) return 0;   // Dow melawan EMA = veto
   return emaDir;
}

//+------------------------------------------------------------------+
//| POC volume profile sederhana: bucket harga dengan tick volume    |
//| terbesar dari bar tertutup. Bukan volume asli bursa — tick       |
//| volume broker, dipakai hanya sebagai 1 poin confluence.          |
//+------------------------------------------------------------------+
double CalcPOC(double &high[], double &low[], long &tickVol[], int bars, double atr)
{
   if(atr <= 0) return 0.0;
   double bucket = atr * 0.25;
   double lo = low[0], hi = high[0];
   for(int i = 1; i < bars; i++)
   {
      if(low[i] < lo) lo = low[i];
      if(high[i] > hi) hi = high[i];
   }
   int n = (int)MathFloor((hi - lo) / bucket) + 1;
   if(n <= 0 || n > 500) return 0.0;
   double vol[];
   ArrayResize(vol, n);
   ArrayInitialize(vol, 0.0);
   for(int i = 0; i < bars; i++)
   {
      double mid = (high[i] + low[i]) * 0.5;
      int idx = (int)MathFloor((mid - lo) / bucket);
      if(idx >= 0 && idx < n) vol[idx] += (double)tickVol[i];
   }
   int best = 0;
   for(int i = 1; i < n; i++) if(vol[i] > vol[best]) best = i;
   return lo + (best + 0.5) * bucket;
}

//+------------------------------------------------------------------+
//| Zona supply/demand segar: base rapat lalu harga menjauh kuat,    |
//| dan harga belum kembali menembus zona. Mengembalikan true bila   |
//| close bar sinyal berada di zona searah (demand untuk long,       |
//| supply untuk short). Hanya bar tertutup.                         |
//+------------------------------------------------------------------+
bool InFreshZone(double &o[], double &h[], double &l[], double &c[],
                 int bars, double atr, int dir)
{
   if(atr <= 0) return false;
   for(int i = 3; i < bars - 3; i++)
   {
      double baseHi = MathMax(h[i], MathMax(h[i+1], h[i+2]));
      double baseLo = MathMin(l[i], MathMin(l[i+1], l[i+2]));
      if(baseHi - baseLo > InpZoneBaseATR * atr) continue;   // base tidak rapat
      if(dir > 0)
      {
         // demand: setelah base harga rally menjauh ke atas (bar lebih baru = indeks kecil)
         bool moved = (h[i-1] - baseHi >= InpZoneMoveATR * atr) ||
                      (h[i-2] - baseHi >= InpZoneMoveATR * atr);
         bool fresh = true;
         for(int j = 0; j < i; j++) if(c[j] < baseLo) { fresh = false; break; }
         if(moved && fresh && c[0] >= baseLo - InpZoneTolATR * atr &&
            c[0] <= baseHi + InpZoneTolATR * atr) return true;
      }
      else
      {
         bool moved = (baseLo - l[i-1] >= InpZoneMoveATR * atr) ||
                      (baseLo - l[i-2] >= InpZoneMoveATR * atr);
         bool fresh = true;
         for(int j = 0; j < i; j++) if(c[j] > baseHi) { fresh = false; break; }
         if(moved && fresh && c[0] <= baseHi + InpZoneTolATR * atr &&
            c[0] >= baseLo - InpZoneTolATR * atr) return true;
      }
   }
   return false;
}

//+------------------------------------------------------------------+
//| Skor confluence /8 searah bias, semua dari bar tertutup:         |
//|  1 bias EMA/Dow  2 BOS  3 sweep  4 order block  5 volume         |
//|  6 dekat POC     7 zona S&D segar   8 CRT rejection              |
//+------------------------------------------------------------------+
int ConfluenceScore(SymbolState &s, int dir, double atr, string &detail)
{
   detail = "";
   int bars = MathMax(InpProfileBars, InpZoneLookback) + 5;
   double o[], h[], l[], c[];
   long v[];
   if(!LoadClosedBars(s.name, InpEntryTF, bars, o, h, l, c, v)) return -1;
   int score = 1;                       // poin 1: bias sudah lolos sebelum dipanggil
   detail += "bias ";
   int sw = MathMin(InpSwingLookback, bars - 2);
   double swingHi = h[1], swingLo = l[1];
   for(int i = 2; i <= sw; i++)
   {
      if(h[i] > swingHi) swingHi = h[i];
      if(l[i] < swingLo) swingLo = l[i];
   }
   // 2. BOS: close bar sinyal menembus swing searah
   if((dir > 0 && c[0] > swingHi) || (dir < 0 && c[0] < swingLo))
   { score++; detail += "BOS "; }
   // 3. Sweep: wick menembus swing lawan lalu close kembali searah
   if(dir > 0 && l[0] < swingLo && c[0] > swingLo) { score++; detail += "sweep "; }
   if(dir < 0 && h[0] > swingHi && c[0] < swingHi) { score++; detail += "sweep "; }
   // 4. Order block sederhana: candle lawan terakhir sebelum dorongan
   //    searah, dan close sekarang masih dekat zona candle itu.
   for(int i = 1; i < MathMin(15, bars - 1); i++)
   {
      bool oppCandle = (dir > 0) ? (c[i] < o[i]) : (c[i] > o[i]);
      bool impulse   = (dir > 0) ? (c[i-1] > h[i]) : (c[i-1] < l[i]);
      if(oppCandle && impulse)
      {
         double obHi = h[i], obLo = l[i];
         if(c[0] >= obLo - InpZoneTolATR * atr && c[0] <= obHi + InpZoneTolATR * atr)
         { score++; detail += "OB "; }
         break;
      }
   }
   // 5. Volume tick bar sinyal di atas rata-rata 20 bar
   double volAvg = 0.0;
   for(int i = 1; i <= 20; i++) volAvg += (double)v[i];
   volAvg /= 20.0;
   if(volAvg > 0 && (double)v[0] > volAvg) { score++; detail += "vol "; }
   // 6. Dekat POC
   double poc = CalcPOC(h, l, v, MathMin(InpProfileBars, bars), atr);
   if(poc > 0 && MathAbs(c[0] - poc) <= InpPocTolATR * atr)
   { score++; detail += "POC "; }
   // 7. Zona supply/demand segar
   if(InFreshZone(o, h, l, c, MathMin(InpZoneLookback, bars), atr, dir))
   { score++; detail += "S&D "; }
   // 8. CRT: rejection terhadap range candle acuan terbesar
   int crtN = MathMin(InpCrtLookback, bars - 1);
   int mother = 1;
   for(int i = 2; i <= crtN; i++)
      if(h[i] - l[i] > h[mother] - l[mother]) mother = i;
   if(dir > 0 && l[0] < l[mother] && c[0] > l[mother]) { score++; detail += "CRT "; }
   if(dir < 0 && h[0] > h[mother] && c[0] < h[mother]) { score++; detail += "CRT "; }
   return score;
}

//+------------------------------------------------------------------+
//| Risiko uang dari jarak SL memakai tick value broker.             |
//| Mengembalikan -1 bila data broker tidak valid.                   |
//+------------------------------------------------------------------+
double RiskMoney(string symbol, double lot, double slDistance)
{
   double tickValue = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_VALUE);
   double tickSize  = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tickValue <= 0 || tickSize <= 0 || lot <= 0 || slDistance <= 0) return -1.0;
   return (slDistance / tickSize) * tickValue * lot;
}
double NormalizeLot(string symbol, double lot)
{
   double step = SymbolInfoDouble(symbol, SYMBOL_VOLUME_STEP);
   double vmin = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN);
   double vmax = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MAX);
   if(step <= 0) step = 0.01;
   lot = MathFloor(lot / step) * step;
   if(lot < vmin) lot = vmin;
   if(lot > vmax) lot = vmax;
   return NormalizeDouble(lot, 2);
}

//+------------------------------------------------------------------+
//| Posisi terbuka milik magic ini di pair MANA PUN (maks 1 total).  |
//+------------------------------------------------------------------+
int CountOwnPositions(ulong &ticketOut)
{
   ticketOut = 0;
   int count = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      if(PositionGetInteger(POSITION_MAGIC) == (long)InpMagic)
      { count++; ticketOut = ticket; }
   }
   return count;
}

//+------------------------------------------------------------------+
//| Hitung trade hari ini (WIB) + PnL terealisasi hari ini dari      |
//| history deal magic ini. Dipanggil saat init dan ganti hari,     |
//| supaya restart EA tidak mereset batas harian.                    |
//+------------------------------------------------------------------+
void RefreshDailyStats()
{
   datetime nowServer = TimeCurrent();
   // Awal hari WIB dalam waktu server: WIB = server + (7-offset) jam
   datetime nowWIB = ServerToWIB(nowServer);
   MqlDateTime dt;
   TimeToStruct(nowWIB, dt);
   dt.hour = 0; dt.min = 0; dt.sec = 0;
   datetime dayStartWIB = StructToTime(dt);
   datetime dayStartServer = dayStartWIB - (7 - InpServerGMTOffset) * 3600;
   g_tradesToday = 0;
   double pnl = 0.0;
   if(HistorySelect(dayStartServer, nowServer))
   {
      int total = HistoryDealsTotal();
      for(int i = 0; i < total; i++)
      {
         ulong deal = HistoryDealGetTicket(i);
         if(deal == 0) continue;
         if(HistoryDealGetInteger(deal, DEAL_MAGIC) != (long)InpMagic) continue;
         long entry = HistoryDealGetInteger(deal, DEAL_ENTRY);
         if(entry == DEAL_ENTRY_IN) g_tradesToday++;
         if(entry == DEAL_ENTRY_OUT || entry == DEAL_ENTRY_INOUT)
            pnl += HistoryDealGetDouble(deal, DEAL_PROFIT)
                 + HistoryDealGetDouble(deal, DEAL_SWAP)
                 + HistoryDealGetDouble(deal, DEAL_COMMISSION);
      }
   }
   // Saldo awal hari = balance sekarang - PnL terealisasi hari ini.
   // Daily loss lalu dihitung dari equity berjalan terhadap angka ini,
   // sehingga floating posisi terbuka ikut terhitung sebagai risiko hari ini.
   g_dayStartEquity = AccountInfoDouble(ACCOUNT_BALANCE) - pnl;
   g_dailyStop = false;
}
bool DailyLimitHit()
{
   if(g_dailyStop) return true;
   if(g_tradesToday >= InpMaxTradesDay) { g_dailyStop = true; return true; }
   if(g_dayStartEquity > 0)
   {
      double lossPct = (g_dayStartEquity - AccountInfoDouble(ACCOUNT_EQUITY))
                       / g_dayStartEquity * 100.0;
      if(lossPct >= InpDailyLossPct) { g_dailyStop = true; return true; }
   }
   return false;
}

//+------------------------------------------------------------------+
//| Eksekusi order dengan SL/TP wajib, retry requote terbatas,       |
//| penanganan retcode eksplisit. Tidak ada loop tanpa batas.        |
//+------------------------------------------------------------------+
bool SendEntry(SymbolState &s, int dir, double slDist, double tpDist, string comment)
{
   string symbol = s.name;
   int digits = (int)SymbolInfoInteger(symbol, SYMBOL_DIGITS);
   double point = SymbolInfoDouble(symbol, SYMBOL_POINT);
   long stopsLevel = SymbolInfoInteger(symbol, SYMBOL_TRADE_STOPS_LEVEL);
   double minDist = (stopsLevel + 1) * point;
   if(slDist < minDist) slDist = minDist;
   if(tpDist < minDist) tpDist = minDist;
   if(slDist <= 0 || tpDist <= 0)
   {
      Print("ENTRY DITOLAK internal: SL/TP nol untuk ", symbol);
      return false;
   }
   double lot = NormalizeLot(symbol, InpFixedLot);
   // Cek margin sebelum kirim
   double price0 = (dir > 0) ? SymbolInfoDouble(symbol, SYMBOL_ASK)
                             : SymbolInfoDouble(symbol, SYMBOL_BID);
   double marginNeed = 0.0;
   ENUM_ORDER_TYPE otype = (dir > 0) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   if(!OrderCalcMargin(otype, symbol, lot, price0, marginNeed) ||
      marginNeed > AccountInfoDouble(ACCOUNT_MARGIN_FREE))
   {
      s.skip[SKIP_MARGIN]++;
      g_lastEvent = symbol + ": margin tidak cukup, entry dilewati";
      return false;
   }
   for(int attempt = 0; attempt <= InpOrderRetry; attempt++)
   {
      MqlTick tick;
      if(!SymbolInfoTick(symbol, tick) || tick.ask <= 0 || tick.bid <= 0)
      {
         g_lastEvent = symbol + ": tick tidak valid (koneksi/market closed?)";
         break;
      }
      double price = (dir > 0) ? tick.ask : tick.bid;
      double sl = (dir > 0) ? price - slDist : price + slDist;
      double tp = (dir > 0) ? price + tpDist : price - tpDist;
      MqlTradeRequest req;
      MqlTradeResult  res;
      ZeroMemory(req);
      ZeroMemory(res);
      req.action       = TRADE_ACTION_DEAL;
      req.symbol       = symbol;
      req.volume       = lot;
      req.type         = otype;
      req.price        = NormalizeDouble(price, digits);
      req.sl           = NormalizeDouble(sl, digits);
      req.tp           = NormalizeDouble(tp, digits);
      req.deviation    = (ulong)InpDeviationPoints;
      req.magic        = InpMagic;
      req.comment      = comment;
      long filling = SymbolInfoInteger(symbol, SYMBOL_FILLING_MODE);
      if((filling & SYMBOL_FILLING_IOC) != 0)      req.type_filling = ORDER_FILLING_IOC;
      else if((filling & SYMBOL_FILLING_FOK) != 0) req.type_filling = ORDER_FILLING_FOK;
      else                                         req.type_filling = ORDER_FILLING_RETURN;
      bool sent = OrderSend(req, res);
      uint rc = res.retcode;
      if(sent && (rc == TRADE_RETCODE_DONE || rc == TRADE_RETCODE_DONE_PARTIAL))
      {
         if(rc == TRADE_RETCODE_DONE_PARTIAL)
            Print("PARTIAL FILL ", symbol, " volume terisi ", res.volume,
                  " dari ", lot, " — posisi dikelola apa adanya, tidak entry ulang");
         g_tradesToday++;
         g_lastEvent = StringFormat("%s %s %.2f lot @ %.*f SL %.*f TP %.*f",
                                    symbol, (dir > 0 ? "BUY" : "SELL"), res.volume,
                                    digits, res.price, digits, req.sl, digits, req.tp);
         Print(g_lastEvent);
         return true;
      }
      Print("OrderSend gagal ", symbol, " retcode=", rc, " ", res.comment,
            " percobaan ", attempt + 1);
      // Requote / harga berubah / koneksi sesaat: coba lagi terbatas.
      if(rc == TRADE_RETCODE_REQUOTE || rc == TRADE_RETCODE_PRICE_CHANGED ||
         rc == TRADE_RETCODE_PRICE_OFF || rc == TRADE_RETCODE_CONNECTION)
      {
         Sleep(300);
         continue;
      }
      // Market closed, invalid stops, no money, dll: berhenti, cooldown.
      break;
   }
   g_cooldownUntil = TimeCurrent() + InpCooldownSec;
   return false;
}

//+------------------------------------------------------------------+
//| Manajemen posisi terbuka: breakeven +0,7R dan Friday flat.       |
//| SL hanya digeser MENGURANGI risiko, tidak pernah dilebarkan.     |
//+------------------------------------------------------------------+
bool ClosePosition(ulong ticket, string symbol, long type);   // deklarasi awal
void ManagePosition()
{
   ulong ticket;
   if(CountOwnPositions(ticket) == 0 || ticket == 0) return;
   if(!PositionSelectByTicket(ticket)) return;
   string symbol = PositionGetString(POSITION_SYMBOL);
   long type = PositionGetInteger(POSITION_TYPE);
   double open = PositionGetDouble(POSITION_PRICE_OPEN);
   double sl   = PositionGetDouble(POSITION_SL);
   double tp   = PositionGetDouble(POSITION_TP);
   if(sl <= 0 || tp <= 0)
   {
      // Seharusnya tidak pernah terjadi (SL/TP wajib saat entry).
      // Bila broker/partial membuat SL kosong: tutup demi keamanan.
      Print("PERINGATAN: posisi ", ticket, " tanpa SL/TP — ditutup demi keamanan");
      ClosePosition(ticket, symbol, type);
      return;
   }
   // Friday flat opsional
   if(InpFridayFlat)
   {
      MqlDateTime dt;
      TimeToStruct(ServerToWIB(TimeCurrent()), dt);
      if(dt.day_of_week == 5 && dt.hour >= InpFridayFlatWIB)
      {
         ClosePosition(ticket, symbol, type);
         g_lastEvent = symbol + ": ditutup Friday flat";
         return;
      }
   }
   if(!InpUseBreakeven) return;
   double risk = MathAbs(open - sl);
   if(risk <= 0) return;
   // Jarak awal SL tidak tersimpan; R dihitung dari jarak SL sekarang.
   // Setelah BE terpasang sl == open sehingga fungsi ini berhenti sendiri.
   bool alreadyBE = (type == POSITION_TYPE_BUY) ? (sl >= open) : (sl <= open);
   if(alreadyBE) return;
   double bid = SymbolInfoDouble(symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(symbol, SYMBOL_ASK);
   bool reached = (type == POSITION_TYPE_BUY)
                  ? (bid >= open + InpBreakevenR * risk)
                  : (ask <= open - InpBreakevenR * risk);
   if(!reached) return;
   int digits = (int)SymbolInfoInteger(symbol, SYMBOL_DIGITS);
   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);
   req.action   = TRADE_ACTION_SLTP;
   req.symbol   = symbol;
   req.position = ticket;
   req.sl       = NormalizeDouble(open, digits);
   req.tp       = tp;
   req.magic    = InpMagic;
   if(!OrderSend(req, res) || res.retcode != TRADE_RETCODE_DONE)
      Print("Geser breakeven gagal ", symbol, " retcode=", res.retcode, " ", res.comment);
   else
      g_lastEvent = symbol + ": SL digeser ke breakeven";
}
bool ClosePosition(ulong ticket, string symbol, long type)
{
   if(!PositionSelectByTicket(ticket)) return false;
   double volume = PositionGetDouble(POSITION_VOLUME);
   MqlTick tick;
   if(!SymbolInfoTick(symbol, tick)) return false;
   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);
   req.action    = TRADE_ACTION_DEAL;
   req.symbol    = symbol;
   req.volume    = volume;
   req.type      = (type == POSITION_TYPE_BUY) ? ORDER_TYPE_SELL : ORDER_TYPE_BUY;
   req.price     = (type == POSITION_TYPE_BUY) ? tick.bid : tick.ask;
   req.deviation = (ulong)InpDeviationPoints;
   req.magic     = InpMagic;
   req.position  = ticket;
   long filling = SymbolInfoInteger(symbol, SYMBOL_FILLING_MODE);
   if((filling & SYMBOL_FILLING_IOC) != 0)      req.type_filling = ORDER_FILLING_IOC;
   else if((filling & SYMBOL_FILLING_FOK) != 0) req.type_filling = ORDER_FILLING_FOK;
   else                                         req.type_filling = ORDER_FILLING_RETURN;
   bool ok = OrderSend(req, res) &&
             (res.retcode == TRADE_RETCODE_DONE || res.retcode == TRADE_RETCODE_DONE_PARTIAL);
   if(!ok) Print("Tutup posisi gagal ", symbol, " retcode=", res.retcode, " ", res.comment);
   return ok;
}

//+------------------------------------------------------------------+
//| Evaluasi satu simbol pada bar entry baru. Checklist eksplisit:   |
//| setiap kegagalan menaikkan penghitung alasan skip simbol itu.    |
//+------------------------------------------------------------------+
void EvaluateSymbol(SymbolState &s)
{
   datetime now = TimeCurrent();
   if(!InSessionWIB(now)) { s.skip[SKIP_SESI]++; return; }
   if(InpUseBlackout && InpBlackoutUntil > 0 && now < InpBlackoutUntil)
   { s.skip[SKIP_BLACKOUT]++; return; }
   if(DailyLimitHit()) { s.skip[SKIP_HARIAN]++; return; }
   ulong ticket;
   if(CountOwnPositions(ticket) > 0) { s.skip[SKIP_POSISI]++; return; }
   if(now < g_cooldownUntil) return;
   // Spread per simbol
   long spread = SymbolInfoInteger(s.name, SYMBOL_SPREAD);
   if(s.spreadCap > 0 && spread > s.spreadCap) { s.skip[SKIP_SPREAD]++; return; }
   // ATR + rasio volatilitas
   double atr;
   if(!IndValue(s.hATR, 0, 1, atr) || atr <= 0) { s.skip[SKIP_DATA]++; return; }
   double atrBuf[];
   if(CopyBuffer(s.hATR, 0, 1, InpATRSMAPeriod, atrBuf) < InpATRSMAPeriod)
   { s.skip[SKIP_DATA]++; return; }
   double atrAvg = 0.0;
   for(int i = 0; i < InpATRSMAPeriod; i++) atrAvg += atrBuf[i];
   atrAvg /= InpATRSMAPeriod;
   if(atrAvg <= 0) { s.skip[SKIP_DATA]++; return; }
   double atrRatio = atr / atrAvg;
   if(atrRatio < InpATRMinRatio || atrRatio > InpATRMaxRatio)
   { s.skip[SKIP_ATR]++; return; }
   // ADX regime
   double adx;
   if(!IndValue(s.hADX, 0, 1, adx)) { s.skip[SKIP_DATA]++; return; }
   if(adx < InpMinADX) { s.skip[SKIP_ADX]++; return; }
   // Bias + Dow
   bool dowRange;
   int dir = BiasDirection(s, dowRange);
   s.lastBias = dir;
   if(dir == 0) { s.skip[SKIP_BIAS]++; return; }
   // Skor confluence
   string detail;
   int score = ConfluenceScore(s, dir, atr, detail);
   if(score < 0) { s.skip[SKIP_DATA]++; return; }
   s.lastScore = score;
   int threshold = InpMinScore + (dowRange ? 1 : 0);
   if(score < threshold) { s.skip[SKIP_SKOR]++; return; }
   // No-chase terhadap close bar sinyal (bar tertutup terakhir)
   double sigClose[];
   if(CopyClose(s.name, InpEntryTF, 1, 1, sigClose) < 1)
   { s.skip[SKIP_DATA]++; return; }
   MqlTick tick;
   if(!SymbolInfoTick(s.name, tick)) { s.skip[SKIP_DATA]++; return; }
   double entryPrice = (dir > 0) ? tick.ask : tick.bid;
   if(InpMaxChaseATR > 0 && MathAbs(entryPrice - sigClose[0]) > InpMaxChaseATR * atr)
   { s.skip[SKIP_NOCHASE]++; return; }
   // Margin level minimum (hanya bila sudah ada margin terpakai)
   double marginLevel = AccountInfoDouble(ACCOUNT_MARGIN_LEVEL);
   if(AccountInfoDouble(ACCOUNT_MARGIN) > 0 && marginLevel < InpMinMarginLevel)
   { s.skip[SKIP_MARGIN]++; return; }
   // SL/TP ATR + risiko uang maks 1% equity
   double slDist = MathMin(InpSLAtrMult, InpSLAtrCap) * atr;
   double tpDist = slDist * InpRRMult;
   double lot = NormalizeLot(s.name, InpFixedLot);
   double risk = RiskMoney(s.name, lot, slDist);
   double equity = AccountInfoDouble(ACCOUNT_EQUITY);
   if(risk < 0 || equity <= 0) { s.skip[SKIP_DATA]++; return; }
   if(risk > equity * InpMaxRiskPercent / 100.0)
   {
      s.skip[SKIP_RISIKO]++;
      g_lastEvent = StringFormat("%s: risiko lot %.2f = %.2f > %.1f%% equity %.2f — dilewati",
                                 s.name, lot, risk, InpMaxRiskPercent, equity);
      Print(g_lastEvent);
      return;
   }
   string comment = StringFormat("ECTv2 %s skor%d/8 %s", s.name, score, detail);
   if(StringLen(comment) > 31) comment = StringSubstr(comment, 0, 31);
   SendEntry(s, dir, slDist, tpDist, comment);
}

//+------------------------------------------------------------------+
//| Dashboard ringkas di chart (Comment) + ringkasan skip di log.    |
//+------------------------------------------------------------------+
void DrawDashboard()
{
   string txt = "E.C.T Robot v2 RISET (belum lulus backtest — jangan live)\n";
   txt += StringFormat("Status: %s | Trade hari ini: %d/%d | Batas harian: %s\n",
                       g_enabled ? "ENABLED" : "STOPPED", g_tradesToday,
                       InpMaxTradesDay, DailyLimitHit() ? "TERCAPAI" : "aman");
   ulong ticket;
   int pos = CountOwnPositions(ticket);
   txt += StringFormat("Posisi terbuka (magic ini): %d\n", pos);
   for(int i = 0; i < 4; i++)
   {
      if(!g_sym[i].enabled) continue;
      txt += StringFormat("%s bias %s skor %d/8 | skip: skor %I64d bias %I64d ADX %I64d ATR %I64d spread %I64d sesi %I64d\n",
                          g_sym[i].name,
                          g_sym[i].lastBias > 0 ? "BUY" : g_sym[i].lastBias < 0 ? "SELL" : "-",
                          g_sym[i].lastScore,
                          g_sym[i].skip[SKIP_SKOR], g_sym[i].skip[SKIP_BIAS],
                          g_sym[i].skip[SKIP_ADX], g_sym[i].skip[SKIP_ATR],
                          g_sym[i].skip[SKIP_SPREAD], g_sym[i].skip[SKIP_SESI]);
   }
   txt += "Terakhir: " + g_lastEvent;
   Comment(txt);
}
void PrintSkipSummary(string when)
{
   Print("=== Ringkasan alasan skip ", when, " ===");
   for(int i = 0; i < 4; i++)
   {
      if(!g_sym[i].enabled) continue;
      string line = g_sym[i].name + ":";
      for(int k = 0; k < SKIP_TOTAL; k++)
         line += StringFormat(" %s=%I64d", g_skipNames[k], g_sym[i].skip[k]);
      Print(line);
   }
}

//+------------------------------------------------------------------+
//| Inisialisasi: validasi input + siapkan handle indikator/simbol.  |
//+------------------------------------------------------------------+
int OnInit()
{
   if(InpFixedLot <= 0 || InpMaxRiskPercent <= 0 || InpMaxRiskPercent > 5.0 ||
      InpDailyLossPct <= 0 || InpMaxTradesDay < 1 || InpMinScore < 1 || InpMinScore > 8 ||
      InpSLAtrMult <= 0 || InpRRMult <= 0)
   {
      Print("INPUT TIDAK VALID — EA riset v2 tidak dijalankan");
      return INIT_PARAMETERS_INCORRECT;
   }
   string names[4]  = {InpSymbol1, InpSymbol2, InpSymbol3, InpSymbol4};
   bool   enab[4]   = {InpEnableSymbol1, InpEnableSymbol2, InpEnableSymbol3, InpEnableSymbol4};
   int    caps[4]   = {InpSpreadCap1, InpSpreadCap2, InpSpreadCap3, InpSpreadCap4};
   int enabledCount = 0;
   for(int i = 0; i < 4; i++)
   {
      g_sym[i].name = names[i];
      g_sym[i].enabled = enab[i] && StringLen(names[i]) > 0;
      g_sym[i].spreadCap = caps[i];
      g_sym[i].hATR = INVALID_HANDLE;
      g_sym[i].hEMA = INVALID_HANDLE;
      g_sym[i].hADX = INVALID_HANDLE;
      g_sym[i].lastBarTime = 0;
      g_sym[i].lastScore = 0;
      g_sym[i].lastBias = 0;
      for(int k = 0; k < SKIP_TOTAL; k++) g_sym[i].skip[k] = 0;
      if(!g_sym[i].enabled) continue;
      if(!SymbolSelect(names[i], true))
      {
         Print("Simbol tidak tersedia di broker: ", names[i], " — dinonaktifkan");
         g_sym[i].enabled = false;
         continue;
      }
      g_sym[i].hATR = iATR(names[i], InpEntryTF, InpATRPeriod);
      g_sym[i].hEMA = iMA(names[i], InpBiasTF, InpEMAPeriod, 0, MODE_EMA, PRICE_CLOSE);
      g_sym[i].hADX = iADX(names[i], InpBiasTF, InpADXPeriod);
      if(g_sym[i].hATR == INVALID_HANDLE || g_sym[i].hEMA == INVALID_HANDLE ||
         g_sym[i].hADX == INVALID_HANDLE)
      {
         Print("Handle indikator gagal untuk ", names[i], " — dinonaktifkan");
         g_sym[i].enabled = false;
         continue;
      }
      enabledCount++;
      Print("Scanner aktif: ", names[i], " digits=",
            SymbolInfoInteger(names[i], SYMBOL_DIGITS),
            " spreadCap=", caps[i], " points, tickValue=",
            DoubleToString(SymbolInfoDouble(names[i], SYMBOL_TRADE_TICK_VALUE), 5),
            " tickSize=", DoubleToString(SymbolInfoDouble(names[i], SYMBOL_TRADE_TICK_SIZE), 5));
   }
   if(enabledCount == 0)
   {
      Print("Tidak ada simbol scanner aktif — EA berhenti");
      return INIT_FAILED;
   }
   g_enabled = InpStartEnabled;
   g_currentDayWIB = DayKeyWIB(TimeCurrent());
   RefreshDailyStats();
   Print("E.C.T Robot v2 RISET siap. Status=", g_enabled ? "ENABLED" : "STOPPED",
         " magic=", InpMagic, " maks trade/hari=", InpMaxTradesDay,
         " (v1.31 live tidak disentuh)");
   DrawDashboard();
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   PrintSkipSummary("OnDeinit");
   for(int i = 0; i < 4; i++)
   {
      if(g_sym[i].hATR != INVALID_HANDLE) IndicatorRelease(g_sym[i].hATR);
      if(g_sym[i].hEMA != INVALID_HANDLE) IndicatorRelease(g_sym[i].hEMA);
      if(g_sym[i].hADX != INVALID_HANDLE) IndicatorRelease(g_sym[i].hADX);
   }
   Comment("");
}

//+------------------------------------------------------------------+
//| OnTick: kelola posisi tiap tick; evaluasi entry hanya pada bar   |
//| entry-TF baru tiap simbol (new-bar logic, anti eksekusi ulang).  |
//+------------------------------------------------------------------+
void OnTick()
{
   int dayKey = DayKeyWIB(TimeCurrent());
   if(dayKey != g_currentDayWIB)
   {
      PrintSkipSummary("ganti hari WIB");
      g_currentDayWIB = dayKey;
      RefreshDailyStats();
   }
   ManagePosition();
   if(!g_enabled)
   {
      DrawDashboard();
      return;
   }
   if(!TerminalInfoInteger(TERMINAL_CONNECTED)) return;
   if(!AccountInfoInteger(ACCOUNT_TRADE_ALLOWED)) return;
   for(int i = 0; i < 4; i++)
   {
      if(!g_sym[i].enabled) continue;
      datetime barTime = iTime(g_sym[i].name, InpEntryTF, 0);
      if(barTime == 0 || barTime == g_sym[i].lastBarTime) continue;
      g_sym[i].lastBarTime = barTime;
      EvaluateSymbol(g_sym[i]);
      // Satu posisi total: bila entry baru saja terbuka, simbol lain
      // pada bar yang sama akan kena SKIP_POSISI di EvaluateSymbol.
   }
   DrawDashboard();
}
//+------------------------------------------------------------------+
