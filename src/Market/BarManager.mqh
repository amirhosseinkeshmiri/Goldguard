#ifndef GOLDGUARD_BAR_MANAGER_MQH
#define GOLDGUARD_BAR_MANAGER_MQH

string GGTimeframeLabel(const ENUM_TIMEFRAMES timeframe)
  {
   if(timeframe == GG_ENTRY_TIMEFRAME) return "M15";
   if(timeframe == GG_CONTEXT_TIMEFRAME) return "H1";
   return EnumToString(timeframe);
  }

void GGInitializeTimeframeState(GGTimeframeState &state, const ENUM_TIMEFRAMES timeframe)
  {
   ZeroMemory(state);
   state.timeframe = timeframe;
  }

void GGWarnMarketData(GGTimeframeState &state, const string message, GoldGuardLogger &logger)
  {
   const datetime now = TimeLocal();
   if(state.lastWarningTime == 0 ||
      now - state.lastWarningTime >= GG_DATA_WARNING_INTERVAL_SECONDS)
     {
      logger.Warning(GGTimeframeLabel(state.timeframe) + ": " + message);
      state.lastWarningTime = now;
     }
  }

void GGLogClosedBar(const ENUM_TIMEFRAMES timeframe, const MqlRates &bar,
                    GoldGuardLogger &logger)
  {
   logger.Debug("[" + GGTimeframeLabel(timeframe) + " CLOSED] Time=" +
                TimeToString(bar.time, TIME_DATE | TIME_MINUTES) +
                " Open=" + (string)bar.open +
                " High=" + (string)bar.high +
                " Low=" + (string)bar.low +
                " Close=" + (string)bar.close +
                " Tick Volume=" + (string)bar.tick_volume +
                " Spread=" + (string)bar.spread +
                " Real Volume=" + (string)bar.real_volume);
  }

void GGRefreshTimeframe(const string symbol, const int history_bars,
                        GGTimeframeState &state, GoldGuardLogger &logger)
  {
   bool synchronized = false;
   long available = 0;
   int error = 0;
   const bool status_ok = GGSeriesStatus(symbol, state.timeframe,
                                         synchronized, available, error);
   state.synchronized = status_ok && synchronized;
   state.barsAvailable = available;
   if(!status_ok || !synchronized || available < history_bars + 1)
     {
      state.historyReady = false;
      // A non-blocking request prompts MetaTrader to fetch missing history.
      MqlRates requested[];
      int request_error = 0;
      GGGetClosedBars(symbol, state.timeframe, history_bars, requested, request_error);
      GGWarnMarketData(state, "history not ready; synchronized=" +
                       (state.synchronized ? "YES" : "NO") +
                       " bars=" + (string)available +
                       " requested closed bars=" + IntegerToString(history_bars) +
                       " series error=" + IntegerToString(error) +
                       " CopyRates error=" + IntegerToString(request_error), logger);
      return;
     }
   if(!state.historyReady)
     {
      MqlRates history[];
      if(!GGGetClosedBars(symbol, state.timeframe, history_bars, history, error))
        {
         GGWarnMarketData(state, "CopyRates failed or returned invalid history; symbol=" +
                          symbol + " requested closed bars=" +
                          IntegerToString(history_bars) +
                          " error=" + IntegerToString(error), logger);
         return;
        }
      state.historyReady = true;
      logger.Info(GGTimeframeLabel(state.timeframe) + " history ready: " +
                  IntegerToString(history_bars) + " closed bars validated");
     }

   MqlRates current;
   if(!GGGetCurrentBar(symbol, state.timeframe, current, error))
     {
      state.historyReady = false;
      GGWarnMarketData(state, "current/forming bar unavailable; symbol=" + symbol +
                       " error=" + IntegerToString(error), logger);
      return;
     }
   if(!state.primed)
     {
      MqlRates closed;
      if(!GGGetLatestClosedBar(symbol, state.timeframe, closed, error) ||
         closed.time >= current.time)
        {
         state.historyReady = false;
         GGWarnMarketData(state, "latest closed bar unavailable or inconsistent; symbol=" +
                          symbol + " error=" + IntegerToString(error), logger);
         return;
        }
      state.currentBarOpenTime = current.time;
      state.lastClosedBarTime = closed.time;
      state.primed = true;
      GGLogClosedBar(state.timeframe, closed, logger);
      return; // attachment/first history load is not a new-bar event
     }
   if(current.time == state.currentBarOpenTime)
      return;
   if(current.time < state.currentBarOpenTime)
     {
      state.primed = false;
      GGWarnMarketData(state, "bar time moved backward; resetting baseline", logger);
      return;
     }

   MqlRates closed;
   if(!GGGetLatestClosedBar(symbol, state.timeframe, closed, error) ||
      closed.time >= current.time || closed.time <= state.lastClosedBarTime)
     {
      GGWarnMarketData(state, "new bar seen but closed bar is unavailable or stale; symbol=" +
                       symbol + " error=" + IntegerToString(error), logger);
      return;
     }
   // Commit the transition before logging, so later ticks cannot repeat it.
   state.previousBarOpenTime = state.currentBarOpenTime;
   state.currentBarOpenTime = current.time;
   state.lastClosedBarTime = closed.time;
   state.newBarEvents++;
   logger.Debug("New " + GGTimeframeLabel(state.timeframe) + " bar detected: " +
                TimeToString(current.time, TIME_DATE | TIME_MINUTES));
   GGLogClosedBar(state.timeframe, closed, logger);
  }

void GGInitializeBarManager(GGTimeframeState &m15, GGTimeframeState &h1)
  {
   GGInitializeTimeframeState(m15, GG_ENTRY_TIMEFRAME);
   GGInitializeTimeframeState(h1, GG_CONTEXT_TIMEFRAME);
  }

void GGUpdateBarManager(const string symbol, const int history_bars,
                        GGTimeframeState &m15, GGTimeframeState &h1,
                        GoldGuardLogger &logger)
  {
   GGRefreshTimeframe(symbol, history_bars, m15, logger);
   GGRefreshTimeframe(symbol, history_bars, h1, logger);
  }

void GGLogBarManagerReport(const string symbol, const int history_bars,
                           const GGTimeframeState &m15, const GGTimeframeState &h1,
                           GoldGuardLogger &logger)
  {
   logger.Info("===== Market Data Engine =====");
   logger.Info("Symbol: " + symbol);
   logger.Info("Entry Timeframe: " + GGTimeframeLabel(m15.timeframe));
   logger.Info("Context Timeframe: " + GGTimeframeLabel(h1.timeframe));
   logger.Info("Requested History Bars: " + IntegerToString(history_bars));
   logger.Info("M15 Synchronized: " + (m15.synchronized ? "YES" : "NO"));
   logger.Info("M15 Bars Available: " + (string)m15.barsAvailable);
   logger.Info("M15 Data Ready: " + (m15.historyReady && m15.primed ? "YES" : "NO"));
   logger.Info("H1 Synchronized: " + (h1.synchronized ? "YES" : "NO"));
   logger.Info("H1 Bars Available: " + (string)h1.barsAvailable);
   logger.Info("H1 Data Ready: " + (h1.historyReady && h1.primed ? "YES" : "NO"));
   logger.Info("Market Data Ready: " +
               (m15.historyReady && m15.primed && h1.historyReady && h1.primed ?
                "YES" : "NO"));
  }

#endif
