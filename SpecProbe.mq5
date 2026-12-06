//+------------------------------------------------------------------+
//| SpecProbe.mq5 — cetak spesifikasi simbol + margin (diagnostik)   |
//+------------------------------------------------------------------+
#property version "1.00"
#property strict

int OnInit()
{
   Print("PROBE symbol=", _Symbol,
         " digits=", (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS),
         " point=", DoubleToString(_Point, 5));
   Print("PROBE contractSize=", DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_TRADE_CONTRACT_SIZE), 2),
         " tickValue=", DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE), 5),
         " tickValueLoss=", DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE_LOSS), 5),
         " tickValueProfit=", DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE_PROFIT), 5),
         " tickSize=", DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE), 5));
   Print("PROBE volMin=", DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN), 2),
         " volMax=", DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX), 2),
         " volStep=", DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP), 2),
         " stopsLevel=", (int)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL),
         " freezeLevel=", (int)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_FREEZE_LEVEL));
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   Print("PROBE ask=", DoubleToString(ask, 2), " bid=", DoubleToString(bid, 2),
         " spreadPrice=", DoubleToString(ask - bid, 2),
         " spreadPoints=", DoubleToString((ask - bid) / _Point, 1));
   Print("PROBE account currency=", AccountInfoString(ACCOUNT_CURRENCY),
         " leverage=", (int)AccountInfoInteger(ACCOUNT_LEVERAGE),
         " balance=", DoubleToString(AccountInfoDouble(ACCOUNT_BALANCE), 2),
         " marginFree=", DoubleToString(AccountInfoDouble(ACCOUNT_MARGIN_FREE), 2));
   double lots[3] = {0.01, 0.05, 0.30};
   for(int i = 0; i < 3; i++)
   {
      double m = 0.0;
      bool ok = OrderCalcMargin(ORDER_TYPE_BUY, _Symbol, lots[i], ask, m);
      Print("PROBE marginBuy lot=", DoubleToString(lots[i], 2),
            " ok=", (ok ? "true" : "false"),
            " margin=", DoubleToString(m, 2));
   }
   ExpertRemove();
   return INIT_SUCCEEDED;
}

void OnTick() {}
