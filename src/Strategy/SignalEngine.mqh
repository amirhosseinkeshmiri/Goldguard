#ifndef GOLDGUARD_SIGNAL_ENGINE_MQH
#define GOLDGUARD_SIGNAL_ENGINE_MQH

string GGStrategyReasonText(const ENUM_GG_STRATEGY_REASON reason)
  {
   switch(reason)
     {
      case GG_STRATEGY_OK: return "OK";
      case GG_STRATEGY_DISABLED: return "DISABLED";
      case GG_STRATEGY_INVALID_CONFIG: return "INVALID_CONFIG";
      case GG_STRATEGY_INSUFFICIENT_HISTORY: return "INSUFFICIENT_STRATEGY_HISTORY";
      case GG_STRATEGY_DATA_NOT_READY: return "DATA_NOT_READY";
      case GG_STRATEGY_NO_H1_TREND: return "NO_H1_TREND";
      case GG_STRATEGY_NO_PULLBACK_TOUCH: return "NO_PULLBACK_TOUCH";
      case GG_STRATEGY_PULLBACK_TOO_DEEP: return "PULLBACK_TOO_DEEP";
      case GG_STRATEGY_CONFIRMATION_DIRECTION_FAILED: return "CONFIRMATION_DIRECTION_FAILED";
      case GG_STRATEGY_CONFIRMATION_EMA_FAILED: return "CONFIRMATION_EMA_FAILED";
      case GG_STRATEGY_CONFIRMATION_BREAK_FAILED: return "CONFIRMATION_BREAK_FAILED";
      case GG_STRATEGY_CONFIRMATION_BODY_WEAK: return "CONFIRMATION_BODY_WEAK";
      case GG_STRATEGY_STOP_INVALID: return "STOP_INVALID";
      case GG_STRATEGY_STOP_TOO_CLOSE: return "STOP_TOO_CLOSE";
      case GG_STRATEGY_SIGNAL_LONG: return "SIGNAL_LONG";
      case GG_STRATEGY_SIGNAL_SHORT: return "SIGNAL_SHORT";
     }
   return "UNKNOWN_STRATEGY_REASON";
  }

string GGTrendText(const ENUM_GG_TREND_DIRECTION trend)
  {
   if(trend == GG_TREND_BULLISH) return "BULLISH";
   if(trend == GG_TREND_BEARISH) return "BEARISH";
   return "NONE";
  }

string GGSignalText(const ENUM_GG_SIGNAL_DIRECTION direction)
  {
   if(direction == GG_SIGNAL_LONG) return "LONG";
   if(direction == GG_SIGNAL_SHORT) return "SHORT";
   return "NONE";
  }

bool GGValidStrategyConfig(const GGStrategyConfig &config)
  {
   return config.h1FastEmaPeriod >= 2 && config.h1FastEmaPeriod <= 500 &&
          config.h1SlowEmaPeriod > config.h1FastEmaPeriod &&
          config.h1SlowEmaPeriod <= 500 &&
          config.h1AtrPeriod >= 2 && config.h1AtrPeriod <= 100 &&
          config.m15PullbackEmaPeriod >= 2 &&
          config.m15PullbackEmaPeriod <= 500 &&
          config.m15AtrPeriod >= 2 && config.m15AtrPeriod <= 100 &&
          MathIsValidNumber(config.minTrendSeparationATR) &&
          config.minTrendSeparationATR >= 0.0 &&
          config.minTrendSeparationATR <= 5.0 &&
          MathIsValidNumber(config.maxPullbackDepthATR) &&
          config.maxPullbackDepthATR > 0.0 &&
          config.maxPullbackDepthATR <= 5.0 &&
          MathIsValidNumber(config.minConfirmationBodyRatio) &&
          config.minConfirmationBodyRatio > 0.0 &&
          config.minConfirmationBodyRatio <= 1.0 &&
          config.swingLookbackBars >= 2 && config.swingLookbackBars <= 100 &&
          MathIsValidNumber(config.stopBufferATR) &&
          config.stopBufferATR >= 0.0 && config.stopBufferATR <= 5.0 &&
          MathIsValidNumber(config.initialRiskReward) &&
          config.initialRiskReward > 0.0 && config.initialRiskReward <= 10.0;
  }

int GGStrategyRequiredH1Bars(const GGStrategyConfig &config)
  {
   return MathMax(config.h1SlowEmaPeriod + 100, config.h1AtrPeriod + 2);
  }

int GGStrategyRequiredM15Bars(const GGStrategyConfig &config)
  {
   return MathMax(config.m15PullbackEmaPeriod + 100,
                  MathMax(config.m15AtrPeriod + 3,
                          config.swingLookbackBars + 2));
  }

// Small synthetic check of arithmetic, both directions, rejection paths,
// and outward stop alignment. It never queries or changes an account.
bool GGStrategySelfCheck()
  {
   MqlRates sequence[];
   ArrayResize(sequence, 5);
   for(int i = 0; i < 5; i++)
     {
      ZeroMemory(sequence[i]);
      sequence[i].time = (datetime)(1000 + i * 900);
      sequence[i].open = 10.0 + i;
      sequence[i].close = 10.0 + i;
      sequence[i].high = 11.0 + i;
      sequence[i].low = 9.0 + i;
     }
   double ema = 0.0, atr = 0.0;
   if(!GGStrategyEMA(sequence, 5, 3, 4, ema) ||
      !GGStrategyATR(sequence, 5, 2, 4, atr) ||
      MathAbs(ema - 13.0) > 1e-9 || MathAbs(atr - 2.0) > 1e-9)
      return false;
   if(GGClassifyTrend(110, 105, 104, 100, 10, 0.1) != GG_TREND_BULLISH ||
      GGClassifyTrend(90, 95, 96, 100, 10, 0.1) != GG_TREND_BEARISH ||
      GGClassifyTrend(100, 100, 100, 100, 10, 0.1) != GG_TREND_NONE)
      return false;
   GGStrategyConfig config;
   ZeroMemory(config);
   config.maxPullbackDepthATR = 0.75;
   config.minConfirmationBodyRatio = 0.35;
   MqlRates pullback, long_bar, short_bar;
   ZeroMemory(pullback);
   ZeroMemory(long_bar);
   ZeroMemory(short_bar);
   pullback.time = 1;
   pullback.open = 100;
   pullback.high = 101;
   pullback.low = 99;
   pullback.close = 100;
   long_bar.time = 2;
   long_bar.open = 100.5;
   long_bar.high = 102.5;
   long_bar.low = 100;
   long_bar.close = 102;
   short_bar.time = 2;
   short_bar.open = 99.5;
   short_bar.high = 100;
   short_bar.low = 97.5;
   short_bar.close = 98;
   GGPullbackResult setup;
   ZeroMemory(setup);
   if(GGCheckPullbackConditions(GG_SIGNAL_LONG, pullback, long_bar,
                                100, 100.5, 2, config, setup) != GG_STRATEGY_OK)
      return false;
   ZeroMemory(setup);
   if(GGCheckPullbackConditions(GG_SIGNAL_SHORT, pullback, short_bar,
                                100, 99.5, 2, config, setup) != GG_STRATEGY_OK)
      return false;
   pullback.close = 98;
   ZeroMemory(setup);
   if(GGCheckPullbackConditions(GG_SIGNAL_LONG, pullback, long_bar,
                                100, 100.5, 2, config, setup) !=
      GG_STRATEGY_PULLBACK_TOO_DEEP) return false;
   pullback.close = 100;
   long_bar.open = 101.9;
   long_bar.high = 104;
   ZeroMemory(setup);
   if(GGCheckPullbackConditions(GG_SIGNAL_LONG, pullback, long_bar,
                                100, 100.5, 2, config, setup) !=
      GG_STRATEGY_CONFIRMATION_BODY_WEAK) return false;
   long_bar.open = 100.5;
   long_bar.high = 102.5;
   long_bar.close = 100.8;
   long_bar.low = 100.3;
   ZeroMemory(setup);
   if(GGCheckPullbackConditions(GG_SIGNAL_LONG, pullback, long_bar,
                                100, 100.5, 2, config, setup) !=
      GG_STRATEGY_CONFIRMATION_BREAK_FAILED) return false;
   short_bar.close = 99.2;
   short_bar.low = 99;
   short_bar.high = 99.7;
   ZeroMemory(setup);
   if(GGCheckPullbackConditions(GG_SIGNAL_SHORT, pullback, short_bar,
                                100, 99.5, 2, config, setup) !=
      GG_STRATEGY_CONFIRMATION_BREAK_FAILED) return false;
   config.swingLookbackBars = 3;
   config.stopBufferATR = 0.25;
   GGStrategySignal long_stop, short_stop;
   ZeroMemory(long_stop);
   ZeroMemory(short_stop);
   if(!GGPlanSwingStopAtTick(sequence, 5, config, GG_SIGNAL_LONG,
                            2.0, 0.05, long_stop) ||
      !GGPlanSwingStopAtTick(sequence, 5, config, GG_SIGNAL_SHORT,
                            2.0, 0.05, short_stop) ||
      long_stop.stopLossPrice >= long_stop.swingPrice ||
      short_stop.stopLossPrice <= short_stop.swingPrice)
      return false;
   return MathAbs(GGOutwardPrice(100.07, 0.05, GG_SIGNAL_LONG) - 100.05) < 1e-8 &&
          MathAbs(GGOutwardPrice(100.07, 0.05, GG_SIGNAL_SHORT) - 100.10) < 1e-8;
  }

void GGRefreshStrategyReadiness(const GGStrategyConfig &config,
                                const int history_bars,
                                GoldGuardRuntimeState &state)
  {
   if(!state.strategyEngineChecked)
      state.strategySelfCheckPassed = GGStrategySelfCheck();
   state.strategyEngineChecked = true;
   state.strategyConfigValid = GGValidStrategyConfig(config);
   state.strategyEngineReady = config.enabled && state.strategyConfigValid &&
      state.strategySelfCheckPassed &&
      state.environmentReady && state.marketDataReady &&
      history_bars >= GGStrategyRequiredH1Bars(config) &&
      history_bars >= GGStrategyRequiredM15Bars(config);
  }

ENUM_GG_STRATEGY_REASON GGStrategyReadinessReason(
   const GGStrategyConfig &config, const int history_bars,
   const GoldGuardRuntimeState &state)
  {
   if(!config.enabled) return GG_STRATEGY_DISABLED;
   if(!state.strategyConfigValid) return GG_STRATEGY_INVALID_CONFIG;
   if(!state.strategySelfCheckPassed) return GG_STRATEGY_DATA_NOT_READY;
   if(history_bars < GGStrategyRequiredH1Bars(config) ||
      history_bars < GGStrategyRequiredM15Bars(config))
      return GG_STRATEGY_INSUFFICIENT_HISTORY;
   if(!state.environmentReady || !state.marketDataReady)
      return GG_STRATEGY_DATA_NOT_READY;
   return GG_STRATEGY_OK;
  }

// Public Strategy entry. It reads only closed, validated H1 and M15 bars.
bool GGEvaluateClosedM15(const string symbol, const int history_bars,
                         const GGStrategyConfig &config,
                         const GGTimeframeState &m15_state,
                         const GGTimeframeState &h1_state,
                         GoldGuardRuntimeState &state,
                         GGStrategyEvaluation &result,
                         GoldGuardLogger &logger)
  {
   ZeroMemory(result);
   result.reason = GGStrategyReadinessReason(config, history_bars, state);
   if(result.reason != GG_STRATEGY_OK) return false;
   MqlRates h1[], m15[];
   int error = 0;
   if(!GGGetClosedBars(symbol, GG_CONTEXT_TIMEFRAME, history_bars, h1, error))
     {
      logger.Debug("Strategy H1 closed history unavailable; bars=" +
                   IntegerToString(history_bars) + " error=" + IntegerToString(error));
      state.strategyEngineReady = false;
      result.reason = GG_STRATEGY_DATA_NOT_READY;
      return false;
     }
   if(!GGGetClosedBars(symbol, GG_ENTRY_TIMEFRAME, history_bars, m15, error))
     {
      logger.Debug("Strategy M15 closed history unavailable; bars=" +
                   IntegerToString(history_bars) + " error=" + IntegerToString(error));
      state.strategyEngineReady = false;
      result.reason = GG_STRATEGY_DATA_NOT_READY;
      return false;
     }
   MqlRates current_h1;
   if(!GGGetCurrentBar(symbol, GG_CONTEXT_TIMEFRAME, current_h1, error) ||
      h1[history_bars - 1].time != h1_state.lastClosedBarTime ||
      current_h1.time != h1_state.currentBarOpenTime ||
      m15[history_bars - 1].time != m15_state.lastClosedBarTime)
     {
      logger.Debug("Strategy BarManager/history mismatch; H1 or M15 transition incomplete; error=" +
                   IntegerToString(error));
      result.reason = GG_STRATEGY_DATA_NOT_READY;
      return false;
     }
   if(!GGEvaluateH1Trend(h1, history_bars, config, result.trend))
     {
      logger.Debug("Strategy H1 EMA/ATR calculation failed; fast=" +
                   IntegerToString(config.h1FastEmaPeriod) + " slow=" +
                   IntegerToString(config.h1SlowEmaPeriod) + " bars=" +
                   IntegerToString(history_bars));
      state.strategyEngineReady = false;
      result.reason = GG_STRATEGY_DATA_NOT_READY;
      return false;
     }
   result.pullback.pullbackBarTime = m15[history_bars - 2].time;
   result.pullback.confirmationBarTime = m15[history_bars - 1].time;
   if(result.trend.direction == GG_TREND_NONE)
     {
      const int latest = history_bars - 1;
      if(!GGStrategyEMA(m15, history_bars, config.m15PullbackEmaPeriod,
                        latest - 1, result.pullback.pullbackEma) ||
         !GGStrategyEMA(m15, history_bars, config.m15PullbackEmaPeriod,
                        latest, result.pullback.confirmationEma) ||
         !GGStrategyATR(m15, history_bars, config.m15AtrPeriod,
                        latest - 1, result.pullback.pullbackAtr) ||
         !GGStrategyATR(m15, history_bars, config.m15AtrPeriod,
                        latest, result.pullback.confirmationAtr))
        {
         state.strategyEngineReady = false;
         result.reason = GG_STRATEGY_DATA_NOT_READY;
         return false;
        }
      result.reason = GG_STRATEGY_NO_H1_TREND;
      return false;
     }
   result.reason = GGEvaluateM15Pullback(m15, history_bars, config,
                                          result.trend.direction, result.pullback);
   if(result.reason != GG_STRATEGY_OK)
     {
      if(result.reason == GG_STRATEGY_DATA_NOT_READY)
         state.strategyEngineReady = false;
      return false;
     }
   result.signal.direction = result.pullback.direction;
   result.signal.signalBarTime = result.pullback.confirmationBarTime;
   result.signal.suggestedRiskReward = config.initialRiskReward;
   result.signal.h1Trend = result.trend.direction;
   result.signal.h1FastEma = result.trend.fastEma;
   result.signal.h1SlowEma = result.trend.slowEma;
   result.signal.h1Atr = result.trend.atr;
   result.signal.m15Ema = result.pullback.confirmationEma;
   result.signal.m15Atr = result.pullback.confirmationAtr;
   result.signal.confirmationBodyRatio = result.pullback.confirmationBodyRatio;
   if(!GGPlanSwingStop(symbol, m15, history_bars, config,
                       result.signal.direction, result.signal.m15Atr,
                       result.signal))
     {
      result.reason = GG_STRATEGY_STOP_INVALID;
      return false;
     }
   result.signalFound = true;
   result.reason = result.signal.direction == GG_SIGNAL_LONG ?
      GG_STRATEGY_SIGNAL_LONG : GG_STRATEGY_SIGNAL_SHORT;
   return true;
  }

void GGLogStrategyConfig(const GGStrategyConfig &config,
                         const int history_bars,
                         const GoldGuardRuntimeState &state,
                         GoldGuardLogger &logger)
  {
   logger.Info("===== GoldGuard Strategy V1 =====");
   logger.Info("Strategy: " + (config.enabled ? "ENABLED" : "DISABLED"));
   logger.Info("Context Timeframe: H1; Entry Timeframe: M15");
   logger.Info("H1 Fast/Slow EMA: " + IntegerToString(config.h1FastEmaPeriod) +
               "/" + IntegerToString(config.h1SlowEmaPeriod) +
               "; H1 ATR: " + IntegerToString(config.h1AtrPeriod));
   logger.Info("Minimum EMA Separation: " +
               DoubleToString(config.minTrendSeparationATR, 2) + " ATR");
   logger.Info("M15 Pullback EMA/ATR: " +
               IntegerToString(config.m15PullbackEmaPeriod) + "/" +
               IntegerToString(config.m15AtrPeriod));
   logger.Info("Maximum Pullback Depth: " +
               DoubleToString(config.maxPullbackDepthATR, 2) +
               " ATR; Minimum Confirmation Body Ratio: " +
               DoubleToString(config.minConfirmationBodyRatio, 2));
   logger.Info("Swing Lookback: " + IntegerToString(config.swingLookbackBars) +
               "; Stop Buffer: " + DoubleToString(config.stopBufferATR, 2) + " ATR");
   logger.Info("Initial Risk Reward: " +
               DoubleToString(config.initialRiskReward, 2));
   logger.Info("Requested/Required H1/Required M15 Bars: " +
               IntegerToString(history_bars) + "/" +
               IntegerToString(GGStrategyRequiredH1Bars(config)) + "/" +
               IntegerToString(GGStrategyRequiredM15Bars(config)));
   logger.Info("Strategy Engine Ready: " +
               (state.strategyEngineReady ? "YES" : "NO") +
               "; Reason: " + GGStrategyReasonText(
                  GGStrategyReadinessReason(config, history_bars, state)));
   logger.Info("Execution Engine: NOT IMPLEMENTED. Trading remains unimplemented.");
  }

void GGLogStrategySnapshot(const GGStrategyEvaluation &result,
                           GoldGuardLogger &logger)
  {
   logger.Debug("===== STRATEGY SNAPSHOT DIAGNOSTIC ===== NOT AN ACTIONABLE SIGNAL — NO ORDER WILL BE SENT");
   logger.Debug("H1 Trend: " + GGTrendText(result.trend.direction) +
                "; Close: " + (string)result.trend.h1Close +
                "; Fast EMA current/previous: " +
                (string)result.trend.fastEma + "/" +
                (string)result.trend.previousFastEma +
                "; Slow EMA: " + (string)result.trend.slowEma +
                "; ATR: " + (string)result.trend.atr +
                "; Separation/ATR: " + (string)result.trend.separationATR);
   logger.Debug("Pullback/Confirmation Bar: " +
                TimeToString(result.pullback.pullbackBarTime, TIME_DATE | TIME_MINUTES) +
                "/" + TimeToString(result.pullback.confirmationBarTime,
                                   TIME_DATE | TIME_MINUTES));
   logger.Debug("M15 Pullback/Confirmation EMA: " +
                (string)result.pullback.pullbackEma + "/" +
                (string)result.pullback.confirmationEma +
                "; ATR: " + (string)result.pullback.pullbackAtr + "/" +
                (string)result.pullback.confirmationAtr);
   logger.Debug("Pullback Touch: " + (result.pullback.touchPassed ? "YES" : "NO") +
                "; Depth/ATR: " + (string)result.pullback.pullbackDepth +
                "; Confirmation Direction/EMA/Break/Body: " +
                (result.pullback.directionPassed ? "PASS" : "FAIL") + "/" +
                (result.pullback.emaPassed ? "PASS" : "FAIL") + "/" +
                (result.pullback.breakPassed ? "PASS" : "FAIL") + "/" +
                (result.pullback.bodyPassed ? "PASS" : "FAIL") +
                "; Body Ratio: " + (string)result.pullback.confirmationBodyRatio);
   logger.Debug("Signal: " + GGSignalText(result.signal.direction) +
                "; Reason: " + GGStrategyReasonText(result.reason) +
                "; Suggested Stop: " + (string)result.signal.stopLossPrice);
  }

void GGMaybeStrategySnapshot(const bool debug_enabled, const string symbol,
                             const int history_bars,
                             const GGStrategyConfig &config,
                             const GGTimeframeState &m15_state,
                             const GGTimeframeState &h1_state,
                             GoldGuardRuntimeState &state,
                             GoldGuardLogger &logger)
  {
   if(!debug_enabled || state.strategySnapshotPerformed ||
      !state.strategyEngineReady) return;
   GGStrategyEvaluation result;
   GGEvaluateClosedM15(symbol, history_bars, config, m15_state,
                       h1_state, state, result, logger);
   if(result.reason == GG_STRATEGY_DATA_NOT_READY) return;
   state.strategySnapshotPerformed = true;
   GGLogStrategySnapshot(result, logger);
  }

#endif
