//+------------------------------------------------------------------+
//| EnigmaTrailing_EA_research.mq5                                   |
//| E.C.T — Robot Trailing Stop (RISET, BUKAN LIVE / BUKAN JUAL)     |
//|                                                                  |
//| Konsep quant: trailing TIDAK menciptakan edge. Edge harus datang|
//| dari entry price-action; trailing hanya mengubah distribusi     |
//| exit: kunci profit cepat, potong ekor rugi, biarkan runner.     |
//|                                                                  |
//| Aturan keras: TANPA martingale/grid/averaging-down/scale-in.     |
//| 1 posisi, SL wajib sejak entry, risiko maks 1% equity,           |
//| maks 3 trade/hari, daily loss 3%, 2x kalah beruntun = berhenti.  |
//|                                                                  |
//| Entry (bar tertutup saja, anti-repaint):                         |
//|  Bias M15 EMA50+slope, ADX>=20, regime ATR 0.6-1.8x rata-rata,  |
//|  skor PA >=3/5 (sweep, BOS, rejection, pullback EMA21,          |
//|  displacement) dan WAJIB sweep atau BOS. No-chase 0.5 ATR.       |
//|  SL struktur (swing/sweep) 0.5-1.2 ATR, di luar itu SKIP.        |
//|                                                                  |
//| Exit/trailing (per tick, ratchet satu arah, tidak pernah mundur):|
//|  +0.7R breakeven+buffer, +1.0R partial 50% + kunci +0.3R,        |
//|  trailing ATR + trailing swing M5 terkonfirmasi (ambil yang      |
//|  paling melindungi), ratchet kunci 1.5R->0.8R / 2R->1.3R,        |
//|  hard TP 2.5R, exhaustion exit (engulfing lawan + EMA9),         |
//|  time-stop 90 mnt bila <0.3R, maks hold 4 jam.                   |
//|  Preset QUICK/BALANCED/RUNNER mengubah kecepatan kunci profit.   |
//|                                                                  |
//| Mode manager: InpManagerOnly=true = tidak entry, hanya kelola    |
//| exit posisi. Default hanya magic sendiri; InpManageAllPositions  |
//| =true mengelola posisi manual/EA lain di simbol yang sama        |
//| (premium trailing tool) — posisi tanpa SL diberi SL pelindung    |
//| 1 ATR segera. JANGAN aktifkan manage-all bersama EA lain yang    |
//| juga memodifikasi SL posisi yang sama (rebutan modify).          |
//|                                                                  |
//| Gate jual/live: PF>1.3 DAN equity DD<15% di OOS Jan-Mei 2026     |
//| DAN in-sample Jun-Des 2026, real ticks, sampel cukup, lalu       |
//| forward demo. Belum lulus = tidak live, tidak dijual.            |
//+------------------------------------------------------------------+
#property copyright "E.C.T — Enigma Circle Trade (research)"
#property version   "0.10"
#property strict

enum ENUM_TRAIL_PRESET { TRAIL_QUICK=0, TRAIL_BALANCED=1, TRAIL_RUNNER=2 };

input group "=== Umum / keamanan ==="
input bool   InpStartEnabled       = false;  // true HANYA untuk Strategy Tester
input bool   InpManagerOnly        = false;  // true = hanya trailing, tanpa entry
input bool   InpManageAllPositions = false;  // true = kelola semua posisi simbol ini (hati-hati)
input ulong  InpMagic              = 20261216;
input double InpRiskPercent        = 1.0;    // risiko % equity per trade (maks efektif 1)
input double InpMaxRealRiskPct     = 2.0;    // skip bila lot minimum memaksa risiko di atas ini
input double InpMaxLot             = 0.30;
input int    InpMaxTradesPerDay    = 3;
input double InpDailyLossPct       = 3.0;
input int    InpMaxConsecLosses    = 2;
input int    InpCooldownAfterLossMin = 30;

input group "=== Entry price action ==="
input int    InpMinScore           = 3;      // dari 5, wajib sweep/BOS
input int    InpMinADX             = 20;
input double InpATRMinRatio        = 0.6;
input double InpATRMaxRatio        = 1.8;
input double InpMaxChaseATR        = 0.5;
input double InpMinSLAtr           = 0.5;
input double InpMaxSLAtr           = 1.2;
input int    InpMaxSpreadPoints    = 600;    // XAUUSDc digits 3: ~200 normal
input bool   InpUseSession         = true;
input int    InpSessionStartGMT    = 7;
input int    InpSessionEndGMT      = 20;
input int    InpServerGMTOffset     = 2;      // dipertahankan sama baseline tervalidasi

input group "=== Trailing / exit ==="
input ENUM_TRAIL_PRESET InpPreset  = TRAIL_BALANCED;
input double InpHardTpR            = 2.5;    // TP pengaman sejak entry
input int    InpTimeStopMin        = 90;     // tutup bila <0.3R setelah ini
input int    InpMaxHoldMin         = 240;

int    hAtrM5, hEmaBias, hAdxBias, hEma21, hEma9;
double g_beR, g_partialR, g_partialPct, g_trailAtr, g_lockAfterPartialR;
datetime g_lastBar = 0;

int OnInit()
{
   if(InpPreset==TRAIL_QUICK)       { g_beR=0.5; g_partialR=0.8; g_partialPct=50; g_trailAtr=0.45; g_lockAfterPartialR=0.25; }
   else if(InpPreset==TRAIL_RUNNER) { g_beR=1.0; g_partialR=1.5; g_partialPct=30; g_trailAtr=0.90; g_lockAfterPartialR=0.50; }
   else                             { g_beR=0.7; g_partialR=1.0; g_partialPct=50; g_trailAtr=0.60; g_lockAfterPartialR=0.30; }
   hAtrM5   = iATR(_Symbol, PERIOD_M5, 14);
   hEmaBias = iMA(_Symbol, PERIOD_M15, 50, 0, MODE_EMA, PRICE_CLOSE);
   hAdxBias = iADX(_Symbol, PERIOD_M15, 14);
   hEma21   = iMA(_Symbol, PERIOD_M5, 21, 0, MODE_EMA, PRICE_CLOSE);
   hEma9    = iMA(_Symbol, PERIOD_M5, 9, 0, MODE_EMA, PRICE_CLOSE);
   if(hAtrM5==INVALID_HANDLE || hEmaBias==INVALID_HANDLE || hAdxBias==INVALID_HANDLE ||
      hEma21==INVALID_HANDLE || hEma9==INVALID_HANDLE) return INIT_FAILED;
   Print("ECT Trailing RESEARCH init. StartEnabled=", InpStartEnabled,
         " ManagerOnly=", InpManagerOnly, " ManageAll=", InpManageAllPositions);
   return INIT_SUCCEEDED;
}
void OnDeinit(const int reason) { Comment(""); }

double Buf(int h,int buf,int shift,int count,double &out[])
{
   ArraySetAsSeries(out,true);
   if(CopyBuffer(h,buf,shift,count,out)<count) return 0;
   return out[0];
}
bool Rates(ENUM_TIMEFRAMES tf,int count,MqlRates &r[])
{
   ArraySetAsSeries(r,true);
   return CopyRates(_Symbol,tf,0,count,r)>=count;
}
double AtrNow()
{
   double a[]; return Buf(hAtrM5,0,1,1,a);
}
double AtrAvg()
{
   double a[]; if(Buf(hAtrM5,0,1,50,a)==0) return 0;
   double s=0; for(int i=0;i<50;i++) s+=a[i]; return s/50.0;
}
int GmtHour()
{
   MqlDateTime dt; TimeToStruct(TimeCurrent()-InpServerGMTOffset*3600,dt);
   return dt.hour;
}
bool InSession()
{
   if(!InpUseSession) return true;
   int h=GmtHour();
   return (h>=InpSessionStartGMT && h<InpSessionEndGMT);
}
// swing fraktal 2 bar tiap sisi, hanya bar tertutup; from = shift awal cari
double SwingHigh(MqlRates &r[],int from,int to)
{
   for(int i=from;i<=to && i+2<ArraySize(r);i++)
      if(r[i].high>r[i-1].high && r[i].high>r[i-2].high &&
         r[i].high>r[i+1].high && r[i].high>r[i+2].high) return r[i].high;
   return 0;
}
double SwingLow(MqlRates &r[],int from,int to)
{
   for(int i=from;i<=to && i+2<ArraySize(r);i++)
      if(r[i].low<r[i-1].low && r[i].low<r[i-2].low &&
         r[i].low<r[i+1].low && r[i].low<r[i+2].low) return r[i].low;
   return 0;
}
string GV(ulong ticket,string k){ return "ECTTR_"+IntegerToString((long)ticket)+"_"+k; }
double GVGet(ulong t,string k,double dflt)
{
   string n=GV(t,k);
   return GlobalVariableCheck(n) ? GlobalVariableGet(n) : dflt;
}
void GVSet(ulong t,string k,double v){ GlobalVariableSet(GV(t,k),v); }

ENUM_ORDER_TYPE_FILLING Filling()
{
   long m=SymbolInfoInteger(_Symbol,SYMBOL_FILLING_MODE);
   if((m & SYMBOL_FILLING_IOC)!=0) return ORDER_FILLING_IOC;
   if((m & SYMBOL_FILLING_FOK)!=0) return ORDER_FILLING_FOK;
   return ORDER_FILLING_RETURN;
}
bool SendReq(MqlTradeRequest &req,string what)
{
   MqlTradeResult res; ZeroMemory(res);
   if(!OrderSend(req,res))
   { Print("ECTTR ",what," OrderSend gagal err=",GetLastError()," ret=",res.retcode); return false; }
   if(res.retcode!=TRADE_RETCODE_DONE && res.retcode!=TRADE_RETCODE_DONE_PARTIAL &&
      res.retcode!=TRADE_RETCODE_PLACED)
   { Print("ECTTR ",what," ditolak ret=",res.retcode," ",res.comment); return false; }
   return true;
}
double NormVol(double v)
{
   double step=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
   double mn=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN);
   double mx=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MAX);
   if(step>0) v=MathFloor(v/step)*step;
   return MathMax(0,MathMin(mx,v<mn?0:v));
}
double CalcLot(double slDist)
{
   double tv=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_VALUE);
   double ts=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_SIZE);
   if(tv<=0||ts<=0||slDist<=0) return 0;
   double riskMoney=AccountInfoDouble(ACCOUNT_EQUITY)*MathMin(InpRiskPercent,1.0)/100.0;
   double lot=riskMoney/((slDist/ts)*tv);
   lot=NormVol(MathMin(lot,InpMaxLot));
   double mn=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN);
   if(lot<mn) lot=mn; // lalu cek risiko riil di bawah
   double realRisk=(slDist/ts)*tv*lot;
   if(realRisk>AccountInfoDouble(ACCOUNT_EQUITY)*InpMaxRealRiskPct/100.0) return 0;
   return lot;
}

// ---------- statistik harian / rem ----------
bool DailyStats(int &entries,double &profit,int &consecLoss,datetime &lastLoss)
{
   entries=0; profit=0; consecLoss=0; lastLoss=0;
   MqlDateTime dt; TimeToStruct(TimeCurrent(),dt);
   dt.hour=0; dt.min=0; dt.sec=0;
   if(!HistorySelect(StructToTime(dt),TimeCurrent())) return false;
   // urut waktu: kumpulkan deal keluar magic ini
   for(int i=0;i<HistoryDealsTotal();i++)
   {
      ulong tk=HistoryDealGetTicket(i);
      if(HistoryDealGetString(tk,DEAL_SYMBOL)!=_Symbol) continue;
      if((ulong)HistoryDealGetInteger(tk,DEAL_MAGIC)!=InpMagic) continue;
      long entry=HistoryDealGetInteger(tk,DEAL_ENTRY);
      if(entry==DEAL_ENTRY_IN) entries++;
      if(entry==DEAL_ENTRY_OUT || entry==DEAL_ENTRY_OUT_BY)
      {
         double p=HistoryDealGetDouble(tk,DEAL_PROFIT)+HistoryDealGetDouble(tk,DEAL_SWAP)
                 +HistoryDealGetDouble(tk,DEAL_COMMISSION);
         profit+=p;
         if(p<0){ consecLoss++; lastLoss=(datetime)HistoryDealGetInteger(tk,DEAL_TIME); }
         else if(p>0) consecLoss=0;
      }
   }
   return true;
}
bool BrakesOk(string &why)
{
   int entries,consec; double profit; datetime lastLoss;
   if(!DailyStats(entries,profit,consec,lastLoss)){ why="history gagal"; return false; }
   if(entries>=InpMaxTradesPerDay){ why="maks trade harian"; return false; }
   if(profit<=-AccountInfoDouble(ACCOUNT_EQUITY)*InpDailyLossPct/100.0){ why="daily loss"; return false; }
   if(consec>=InpMaxConsecLosses){ why="kalah beruntun"; return false; }
   if(lastLoss>0 && TimeCurrent()-lastLoss<InpCooldownAfterLossMin*60){ why="cooldown"; return false; }
   return true;
}
int OwnPositions()
{
   int n=0;
   for(int i=PositionsTotal()-1;i>=0;i--)
   {
      ulong t=PositionGetTicket(i);
      if(PositionGetString(POSITION_SYMBOL)==_Symbol &&
         (ulong)PositionGetInteger(POSITION_MAGIC)==InpMagic) n++;
   }
   return n;
}

// ---------- entry price action ----------
bool Setup(int &dir,double &slPrice,string &why)
{
   dir=0; slPrice=0;
   MqlRates m5[],m15[];
   if(!Rates(PERIOD_M5,80,m5)||!Rates(PERIOD_M15,10,m15)){ why="rates"; return false; }
   double atr=AtrNow(), avg=AtrAvg();
   if(atr<=0||avg<=0){ why="atr"; return false; }
   double ratio=atr/avg;
   if(ratio<InpATRMinRatio||ratio>InpATRMaxRatio){ why="regime ATR"; return false; }
   double emaB[],adx[],ema21[];
   if(Buf(hEmaBias,0,1,6,emaB)==0||Buf(hAdxBias,0,1,1,adx)==0||Buf(hEma21,0,1,1,ema21)==0)
   { why="indikator"; return false; }
   if(adx[0]<InpMinADX){ why="ADX"; return false; }
   int bias=0;
   if(m15[1].close>emaB[0] && emaB[0]>emaB[5]) bias=1;
   if(m15[1].close<emaB[0] && emaB[0]<emaB[5]) bias=-1;
   if(bias==0){ why="bias"; return false; }
   dir=bias;
   double swH=SwingHigh(m5,6,40), swL=SwingLow(m5,6,40);
   if(swH<=0||swL<=0){ why="swing"; return false; }
   bool sweep=false,bos=false,rejection=false,pullback=false,displacement=false;
   double sweepExtreme=0;
   for(int i=1;i<=4;i++)
   {
      if(dir>0 && m5[i].low<swL-0.1*atr && m5[i].close>swL){ sweep=true; sweepExtreme=m5[i].low; }
      if(dir<0 && m5[i].high>swH+0.1*atr && m5[i].close<swH){ sweep=true; sweepExtreme=m5[i].high; }
   }
   for(int i=1;i<=3;i++)
   {
      if(dir>0 && m5[i].close>swH) bos=true;
      if(dir<0 && m5[i].close<swL) bos=true;
   }
   double body=MathAbs(m5[1].close-m5[1].open);
   double range=m5[1].high-m5[1].low;
   bool bullCandle=m5[1].close>m5[1].open, bearCandle=m5[1].close<m5[1].open;
   double lowerWick=MathMin(m5[1].open,m5[1].close)-m5[1].low;
   double upperWick=m5[1].high-MathMax(m5[1].open,m5[1].close);
   if(dir>0 && bullCandle && (lowerWick>=0.5*range || (bearCandle==false && m5[1].close>m5[2].open && m5[1].open<m5[2].close)))
      rejection=true;
   if(dir<0 && bearCandle && (upperWick>=0.5*range || (m5[1].close<m5[2].open && m5[1].open>m5[2].close)))
      rejection=true;
   if(MathAbs(m5[1].close-ema21[0])<=0.6*atr) pullback=true;
   if(body>=0.8*atr && ((dir>0&&bullCandle)||(dir<0&&bearCandle))) displacement=true;
   int score=(sweep?1:0)+(bos?1:0)+(rejection?1:0)+(pullback?1:0)+(displacement?1:0);
   if(score<InpMinScore || (!sweep && !bos))
   { why="skor "+IntegerToString(score); return false; }
   double tick=SymbolInfoDouble(_Symbol,SYMBOL_BID);
   if(dir>0) tick=SymbolInfoDouble(_Symbol,SYMBOL_ASK);
   if(MathAbs(tick-m5[1].close)>InpMaxChaseATR*atr){ why="no-chase"; return false; }
   double structSL = sweep ? sweepExtreme : (dir>0?swL:swH);
   slPrice = dir>0 ? structSL-0.1*atr : structSL+0.1*atr;
   double dist=MathAbs(tick-slPrice);
   if(dist<InpMinSLAtr*atr || dist>InpMaxSLAtr*atr){ why="SL struktur di luar 0.5-1.2 ATR"; return false; }
   why="skor "+IntegerToString(score)+"/5 sweep="+(sweep?"Y":"N")+" bos="+(bos?"Y":"N");
   return true;
}
void TryEntry()
{
   if(!InpStartEnabled || InpManagerOnly) return;
   if(OwnPositions()>0) return;               // 1 posisi, tanpa averaging
   if(!InSession()) return;
   long spread=SymbolInfoInteger(_Symbol,SYMBOL_SPREAD);
   if(InpMaxSpreadPoints>0 && spread>InpMaxSpreadPoints) return;
   string why;
   if(!BrakesOk(why)) return;
   int dir; double sl;
   if(!Setup(dir,sl,why)) return;
   double price=dir>0?SymbolInfoDouble(_Symbol,SYMBOL_ASK):SymbolInfoDouble(_Symbol,SYMBOL_BID);
   double dist=MathAbs(price-sl);
   double lot=CalcLot(dist);
   if(lot<=0){ Print("ECTTR skip: lot/risiko riil"); return; }
   double tp=dir>0?price+InpHardTpR*dist:price-InpHardTpR*dist;
   int dg=(int)SymbolInfoInteger(_Symbol,SYMBOL_DIGITS);
   MqlTradeRequest req; ZeroMemory(req);
   req.action=TRADE_ACTION_DEAL; req.symbol=_Symbol; req.magic=InpMagic;
   req.volume=lot; req.type=dir>0?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
   req.price=NormalizeDouble(price,dg);
   req.sl=NormalizeDouble(sl,dg);              // SL WAJIB sejak entry
   req.tp=NormalizeDouble(tp,dg);
   req.deviation=20; req.type_filling=Filling();
   req.comment="ECT Trailing PA";
   if(SendReq(req,"entry"))
      Print("ECTTR entry ",dir>0?"BUY":"SELL"," lot=",lot," ",why);
}

// ---------- trailing manager ----------
bool ModifySL(ulong ticket,double newSL,double tp)
{
   int dg=(int)SymbolInfoInteger(_Symbol,SYMBOL_DIGITS);
   MqlTradeRequest req; ZeroMemory(req);
   req.action=TRADE_ACTION_SLTP; req.symbol=_Symbol; req.position=ticket;
   req.sl=NormalizeDouble(newSL,dg); req.tp=NormalizeDouble(tp,dg);
   return SendReq(req,"modify SL");
}
bool CloseVol(ulong ticket,long type,double vol,string why)
{
   double bid=SymbolInfoDouble(_Symbol,SYMBOL_BID);
   double ask=SymbolInfoDouble(_Symbol,SYMBOL_ASK);
   MqlTradeRequest req; ZeroMemory(req);
   req.action=TRADE_ACTION_DEAL; req.symbol=_Symbol; req.position=ticket;
   req.magic=InpMagic; req.volume=vol;
   req.type=(type==POSITION_TYPE_BUY)?ORDER_TYPE_SELL:ORDER_TYPE_BUY;
   req.price=(type==POSITION_TYPE_BUY)?bid:ask;
   req.deviation=20; req.type_filling=Filling(); req.comment=why;
   return SendReq(req,why);
}
void ManageOne(ulong ticket)
{
   if(!PositionSelectByTicket(ticket)) return;
   long type=PositionGetInteger(POSITION_TYPE);
   double open=PositionGetDouble(POSITION_PRICE_OPEN);
   double sl=PositionGetDouble(POSITION_SL);
   double tp=PositionGetDouble(POSITION_TP);
   double vol=PositionGetDouble(POSITION_VOLUME);
   datetime opened=(datetime)PositionGetInteger(POSITION_TIME);
   double bid=SymbolInfoDouble(_Symbol,SYMBOL_BID);
   double ask=SymbolInfoDouble(_Symbol,SYMBOL_ASK);
   double spread=ask-bid;
   double atr=AtrNow(); if(atr<=0) return;
   bool buy=(type==POSITION_TYPE_BUY);
   double px=buy?bid:ask;
   // posisi tanpa SL: pasang pelindung segera, jangan dibiarkan telanjang
   if(sl<=0)
   {
      double protect=buy?open-atr:open+atr;
      if(ModifySL(ticket,protect,tp)) GVSet(ticket,"R",atr);
      return;
   }
   double risk=GVGet(ticket,"R",0);
   if(risk<=0){ risk=MathAbs(open-sl); GVSet(ticket,"R",risk); }
   if(risk<=0) return;
   double atrEntry=GVGet(ticket,"A",atr); GVSet(ticket,"A",atrEntry);
   double profitR=(buy?(px-open):(open-px))/risk;
   double extreme=GVGet(ticket,"E",px);
   extreme=buy?MathMax(extreme,px):MathMin(extreme,px);
   GVSet(ticket,"E",extreme);
   double extremeR=(buy?(extreme-open):(open-extreme))/risk;
   int ageMin=(int)((TimeCurrent()-opened)/60);

   // exhaustion price-action: engulfing lawan bar tertutup + tembus EMA9
   if(profitR>=0.5)
   {
      MqlRates m5[]; double ema9[];
      if(Rates(PERIOD_M5,5,m5) && Buf(hEma9,0,1,1,ema9)>0)
      {
         bool oppEngulf = buy ? (m5[1].close<m5[1].open && m5[1].close<m5[2].open && m5[1].close<ema9[0])
                              : (m5[1].close>m5[1].open && m5[1].close>m5[2].open && m5[1].close>ema9[0]);
         if(oppEngulf){ CloseVol(ticket,type,vol,"ECT exhaustion exit"); return; }
      }
   }
   if(ageMin>=InpMaxHoldMin){ CloseVol(ticket,type,vol,"ECT max hold"); return; }
   if(ageMin>=InpTimeStopMin && profitR<0.3){ CloseVol(ticket,type,vol,"ECT time stop"); return; }

   // partial take-profit sekali
   if(extremeR>=g_partialR && GVGet(ticket,"P",0)==0)
   {
      double closeVol=NormVol(vol*g_partialPct/100.0);
      double mn=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN);
      if(closeVol>=mn && vol-closeVol>=mn)
      {
         if(CloseVol(ticket,type,closeVol,"ECT partial TP")) GVSet(ticket,"P",1);
         return; // SL dikunci tick berikutnya dengan data posisi segar
      }
      GVSet(ticket,"P",1); // volume terlalu kecil untuk partial
   }
   // kandidat SL: ambil yang paling melindungi, ratchet satu arah
   double cand=sl;
   if(extremeR>=g_beR)
      cand=buy?MathMax(cand,open+spread+0.05*risk):MathMin(cand,open-spread-0.05*risk);
   if(GVGet(ticket,"P",0)>0)
      cand=buy?MathMax(cand,open+g_lockAfterPartialR*risk)
              :MathMin(cand,open-g_lockAfterPartialR*risk);
   if(extremeR>=1.5) cand=buy?MathMax(cand,open+0.8*risk):MathMin(cand,open-0.8*risk);
   if(extremeR>=2.0) cand=buy?MathMax(cand,open+1.3*risk):MathMin(cand,open-1.3*risk);
   if(extremeR>=g_beR)
   {
      double trailDist=MathMax(g_trailAtr*atrEntry,0.35*risk);
      double atrCand=buy?extreme-trailDist:extreme+trailDist;
      cand=buy?MathMax(cand,atrCand):MathMin(cand,atrCand);
      MqlRates m5[];
      if(Rates(PERIOD_M5,60,m5))
      {
         double buf=0.1*atrEntry;
         if(buy){ double s=SwingLow(m5,3,30);  if(s>0) cand=MathMax(cand,s-buf); }
         else   { double s=SwingHigh(m5,3,30); if(s>0) cand=MathMin(cand,s+buf); }
      }
   }
   // hormati stops/freeze level + langkah minimum agar tidak spam modify
   double point=SymbolInfoDouble(_Symbol,SYMBOL_POINT);
   double minDist=MathMax(SymbolInfoInteger(_Symbol,SYMBOL_TRADE_STOPS_LEVEL),
                          SymbolInfoInteger(_Symbol,SYMBOL_TRADE_FREEZE_LEVEL))*point;
   if(buy) cand=MathMin(cand,bid-minDist-point);
   else    cand=MathMax(cand,ask+minDist+point);
   double step=MathMax(0.05*atrEntry,point*10);
   bool better=buy?(cand>sl+step):(cand<sl-step);
   if(better) ModifySL(ticket,cand,tp);
}
void ManageAll()
{
   for(int i=PositionsTotal()-1;i>=0;i--)
   {
      ulong t=PositionGetTicket(i);
      if(t==0) continue;
      if(PositionGetString(POSITION_SYMBOL)!=_Symbol) continue;
      bool own=((ulong)PositionGetInteger(POSITION_MAGIC)==InpMagic);
      if(!own && !InpManageAllPositions) continue;
      ManageOne(t);
   }
}
void OnTick()
{
   ManageAll();
   MqlRates r[];
   if(Rates(PERIOD_M5,2,r) && r[0].time!=g_lastBar)
   {
      g_lastBar=r[0].time;
      TryEntry(); // hanya di bar baru, sinyal dari bar tertutup
   }
   Comment("E.C.T Trailing RESEARCH | preset=",
           InpPreset==TRAIL_QUICK?"QUICK":(InpPreset==TRAIL_RUNNER?"RUNNER":"BALANCED"),
           " | posisi=",OwnPositions()," | start=",InpStartEnabled?"ON":"OFF (tester saja)");
}
//+------------------------------------------------------------------+
