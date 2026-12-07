//+------------------------------------------------------------------+
//| BalanceProbe.mq5 - read-only account probe, writes file, closes  |
//+------------------------------------------------------------------+
#property version   "1.00"
#property strict

int OnInit()
  {
   int h = FileOpen("balance_probe.txt", FILE_WRITE|FILE_TXT|FILE_ANSI);
   if(h != INVALID_HANDLE)
     {
      FileWriteString(h, "login=" + IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN)) + "\n");
      FileWriteString(h, "server=" + AccountInfoString(ACCOUNT_SERVER) + "\n");
      FileWriteString(h, "currency=" + AccountInfoString(ACCOUNT_CURRENCY) + "\n");
      FileWriteString(h, "balance=" + DoubleToString(AccountInfoDouble(ACCOUNT_BALANCE), 2) + "\n");
      FileWriteString(h, "equity=" + DoubleToString(AccountInfoDouble(ACCOUNT_EQUITY), 2) + "\n");
      FileWriteString(h, "margin=" + DoubleToString(AccountInfoDouble(ACCOUNT_MARGIN), 2) + "\n");
      FileWriteString(h, "margin_free=" + DoubleToString(AccountInfoDouble(ACCOUNT_MARGIN_FREE), 2) + "\n");
      FileWriteString(h, "leverage=" + IntegerToString(AccountInfoInteger(ACCOUNT_LEVERAGE)) + "\n");
      FileWriteString(h, "trade_allowed=" + IntegerToString(AccountInfoInteger(ACCOUNT_TRADE_ALLOWED)) + "\n");
      FileWriteString(h, "symbol=" + _Symbol + "\n");
      FileWriteString(h, "spread_points=" + IntegerToString(SymbolInfoInteger(_Symbol, SYMBOL_SPREAD)) + "\n");
      FileWriteString(h, "time_current=" + TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS) + "\n");
      FileWriteString(h, "time_gmt=" + TimeToString(TimeGMT(), TIME_DATE|TIME_SECONDS) + "\n");
      FileClose(h);
     }
   TerminalClose(0);
   return(INIT_SUCCEEDED);
  }

void OnTick() {}
//+------------------------------------------------------------------+
