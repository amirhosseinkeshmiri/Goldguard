#ifndef GOLDGUARD_MARKET_DATA_MQH
#define GOLDGUARD_MARKET_DATA_MQH

// A successful query can still report unsynchronized or insufficient history.
bool GGSeriesStatus(const string symbol, const ENUM_TIMEFRAMES timeframe,
                    bool &synchronized, long &bars_available, int &error)
  {
   synchronized = false;
   bars_available = 0;
   error = 0;
   long value = 0;
   ResetLastError();
   if(!SeriesInfoInteger(symbol, timeframe, SERIES_SYNCHRONIZED, value))
     {
      error = GetLastError();
      return false;
     }
   synchronized = (value != 0);
   ResetLastError();
   if(!SeriesInfoInteger(symbol, timeframe, SERIES_BARS_COUNT, value))
     {
      error = GetLastError();
      return false;
     }
   bars_available = value;
   return true;
  }

bool GGValidRate(const MqlRates &rate)
  {
   return rate.time > 0 &&
          MathIsValidNumber(rate.open) && MathIsValidNumber(rate.high) &&
          MathIsValidNumber(rate.low) && MathIsValidNumber(rate.close) &&
          rate.high >= rate.low &&
          rate.high >= rate.open && rate.high >= rate.close &&
          rate.low <= rate.open && rate.low <= rate.close &&
          rate.tick_volume >= 0 && rate.spread >= 0 && rate.real_volume >= 0;
  }

bool GGCopySingleBar(const string symbol, const ENUM_TIMEFRAMES timeframe,
                     const int shift, MqlRates &bar, int &error)
  {
   error = 0;
   MqlRates rates[];
   ArrayResize(rates, 1);
   ArraySetAsSeries(rates, false);
   ResetLastError();
   const int copied = CopyRates(symbol, timeframe, shift, 1, rates);
   if(copied != 1)
     {
      error = GetLastError();
      if(error == 0) error = -2; // incomplete history, without a terminal error
      return false;
     }
   if(!GGValidRate(rates[0]))
     {
      error = -1; // structurally invalid bar
      return false;
     }
   bar = rates[0];
   return true;
  }

// Shift 0 is the current/forming bar. Its OHLC values may still change.
bool GGGetCurrentBar(const string symbol, const ENUM_TIMEFRAMES timeframe,
                     MqlRates &bar, int &error)
  {
   return GGCopySingleBar(symbol, timeframe, 0, bar, error);
  }

// Shift 1 is the most recent fully closed bar.
bool GGGetLatestClosedBar(const string symbol, const ENUM_TIMEFRAMES timeframe,
                          MqlRates &bar, int &error)
  {
   return GGCopySingleBar(symbol, timeframe, 1, bar, error);
  }

// Excludes shift 0. With series indexing disabled, rates[0] is oldest and
// rates[count - 1] is the latest closed bar. Gaps across closures are valid.
bool GGGetClosedBars(const string symbol, const ENUM_TIMEFRAMES timeframe,
                     const int count, MqlRates &rates[], int &error)
  {
   error = 0;
   if(count < 1 || ArrayResize(rates, count) != count)
     {
      error = -3; // invalid count or allocation failure
      return false;
     }
   ArraySetAsSeries(rates, false);
   ResetLastError();
   const int copied = CopyRates(symbol, timeframe, 1, count, rates);
   if(copied != count)
     {
      error = GetLastError();
      if(error == 0) error = -2;
      return false;
     }
   const int expected_seconds = PeriodSeconds(timeframe);
   for(int i = 0; i < copied; i++)
     {
      if(!GGValidRate(rates[i]) ||
         (i > 0 && rates[i].time <= rates[i - 1].time) ||
         (i > 0 && expected_seconds > 0 &&
          rates[i].time - rates[i - 1].time < expected_seconds))
        {
         error = -1;
         return false;
        }
     }
   return true;
  }

bool GGGetCurrentTick(const string symbol, MqlTick &tick, int &error)
  {
   error = 0;
   ResetLastError();
   if(!SymbolInfoTick(symbol, tick))
     {
      error = GetLastError();
      return false;
     }
   if(tick.time <= 0)
     {
      error = -1;
      return false;
     }
   return true;
  }

void GGLogCurrentTick(const string symbol, GoldGuardLogger &logger)
  {
   MqlTick tick;
   int error = 0;
   if(!GGGetCurrentTick(symbol, tick, error))
     {
      logger.Debug("Current tick unavailable for " + symbol + "; error " + IntegerToString(error));
      return;
     }
   logger.Debug("Current tick: bid=" + (string)tick.bid + " ask=" + (string)tick.ask +
                " last=" + (string)tick.last + " time=" +
                TimeToString(tick.time, TIME_DATE | TIME_SECONDS) +
                " time_msc=" + (string)tick.time_msc);
  }

#endif
