#ifndef GOLDGUARD_EXECUTION_VALIDATOR_MQH
#define GOLDGUARD_EXECUTION_VALIDATOR_MQH

string GGExecutionModeText(const ENUM_GG_EXECUTION_MODE mode)
  {
   if(mode == GG_EXECUTION_DISABLED) return "DISABLED";
   if(mode == GG_EXECUTION_CHECK_ONLY) return "CHECK_ONLY";
   if(mode == GG_EXECUTION_DEMO_LIVE) return "DEMO_LIVE";
   return "INVALID";
  }

string GGExecutionReasonText(const ENUM_GG_EXECUTION_REASON reason)
  {
   switch(reason)
     {
      case GG_EXECUTION_OK: return "OK";
      case GG_EXECUTION_DISABLED_REASON: return "EXECUTION_DISABLED";
      case GG_EXECUTION_REJECT_INVALID_CONFIG: return "INVALID_CONFIG";
      case GG_EXECUTION_REJECT_NOT_DEMO: return "NOT_DEMO";
      case GG_EXECUTION_REJECT_ENVIRONMENT_NOT_READY: return "ENVIRONMENT_NOT_READY";
      case GG_EXECUTION_REJECT_MARKET_DATA_NOT_READY: return "MARKET_DATA_NOT_READY";
      case GG_EXECUTION_REJECT_FILTER_ENGINE_NOT_READY: return "FILTER_ENGINE_NOT_READY";
      case GG_EXECUTION_REJECT_RISK_ENGINE_NOT_READY: return "RISK_ENGINE_NOT_READY";
      case GG_EXECUTION_REJECT_STRATEGY_ENGINE_NOT_READY: return "STRATEGY_ENGINE_NOT_READY";
      case GG_EXECUTION_REJECT_STALE_SIGNAL: return "STALE_SIGNAL";
      case GG_EXECUTION_REJECT_DUPLICATE_SIGNAL: return "DUPLICATE_SIGNAL";
      case GG_EXECUTION_REJECT_INVALID_DIRECTION: return "INVALID_DIRECTION";
      case GG_EXECUTION_REJECT_INVALID_VOLUME: return "INVALID_VOLUME";
      case GG_EXECUTION_REJECT_INVALID_STOP: return "INVALID_STOP";
      case GG_EXECUTION_REJECT_INVALID_TARGET: return "INVALID_TARGET";
      case GG_EXECUTION_REJECT_MARKET_ORDERS_NOT_ALLOWED: return "MARKET_ORDERS_NOT_ALLOWED";
      case GG_EXECUTION_REJECT_DIRECTION_NOT_ALLOWED: return "DIRECTION_NOT_ALLOWED";
      case GG_EXECUTION_REJECT_INVALID_TICK: return "INVALID_TICK";
      case GG_EXECUTION_REJECT_FILTERS_CHANGED: return "FILTERS_CHANGED";
      case GG_EXECUTION_REJECT_RISK_CHANGED: return "RISK_CHANGED";
      case GG_EXECUTION_REJECT_UNPROTECTED_POSITION: return "UNPROTECTED_POSITION";
      case GG_EXECUTION_REJECT_FILL_POLICY_UNAVAILABLE: return "FILL_POLICY_UNAVAILABLE";
      case GG_EXECUTION_REJECT_ORDERCHECK_FAILED: return "ORDERCHECK_FAILED";
      case GG_EXECUTION_REJECT_ORDERCHECK_RETCODE: return "ORDERCHECK_RETCODE";
      case GG_EXECUTION_REJECT_ORDERSEND_FAILED: return "ORDERSEND_FAILED";
      case GG_EXECUTION_REJECT_SERVER_REJECTED: return "SERVER_REJECTED";
      case GG_EXECUTION_REJECT_PARTIAL_FILL: return "PARTIAL_FILL";
      case GG_EXECUTION_ACCEPTED_UNCONFIRMED: return "ACCEPTED_UNCONFIRMED";
     }
   return "UNKNOWN_EXECUTION_REASON";
  }

bool GGValidExecutionConfig(const GGExecutionConfig &config)
  {
   return config.mode >= GG_EXECUTION_DISABLED &&
          config.mode <= GG_EXECUTION_DEMO_LIVE &&
          config.maxSignalAgeSeconds >= 1 && config.maxSignalAgeSeconds <= 300 &&
          config.maxDeviationPoints >= 0 && config.maxDeviationPoints <= 1000;
  }

bool GGDemoLiveAllowed(const ENUM_GG_EXECUTION_MODE mode,
                       const ENUM_ACCOUNT_TRADE_MODE account_mode)
  {
   return mode != GG_EXECUTION_DEMO_LIVE ||
          account_mode == ACCOUNT_TRADE_MODE_DEMO;
  }

bool GGSignalAgeValid(const datetime generated_at, const datetime now,
                      const int maximum_seconds)
  {
   return generated_at > 0 && now > 0 && now >= generated_at &&
          now - generated_at <= maximum_seconds;
  }

bool GGExecutionTickValid(const MqlTick &tick, const datetime now,
                          const int maximum_seconds)
  {
   return MathIsValidNumber(tick.bid) && MathIsValidNumber(tick.ask) &&
          tick.bid > 0.0 && tick.ask > 0.0 && tick.ask >= tick.bid &&
          tick.time > 0 && tick.time_msc > 0 && now >= tick.time &&
          now - tick.time <= maximum_seconds;
  }

bool GGExecutionIdentityUsed(const GoldGuardRuntimeState &state,
                             const string symbol, const ulong magic,
                             const datetime signal_bar,
                             const ENUM_GG_SIGNAL_DIRECTION direction)
  {
   if(!state.executionAttempted || state.lastExecutionSymbol != symbol ||
      state.lastExecutionMagic != magic) return false;
   if(state.lastExecutionSignalBarTime == signal_bar &&
      state.lastExecutionDirection == direction) return true;
   // Live signal bars must advance. Reject replayed/older bars as well.
   return signal_bar <= state.lastExecutionSignalBarTime;
  }

bool GGSelectFillingPolicy(const long execution_mode, const long filling_flags,
                           ENUM_ORDER_TYPE_FILLING &selected)
  {
   if(execution_mode != SYMBOL_TRADE_EXECUTION_INSTANT &&
      execution_mode != SYMBOL_TRADE_EXECUTION_REQUEST &&
      execution_mode != SYMBOL_TRADE_EXECUTION_MARKET &&
      execution_mode != SYMBOL_TRADE_EXECUTION_EXCHANGE) return false;
   const bool fok = (filling_flags & SYMBOL_FILLING_FOK) != 0;
   const bool ioc = (filling_flags & SYMBOL_FILLING_IOC) != 0;
   if(execution_mode == SYMBOL_TRADE_EXECUTION_INSTANT ||
      execution_mode == SYMBOL_TRADE_EXECUTION_REQUEST)
     {
      selected = ORDER_FILLING_FOK;
      return true;
     }
   if(fok)
     {
      selected = ORDER_FILLING_FOK;
      return true;
     }
   if(ioc)
     {
      selected = ORDER_FILLING_IOC;
      return true;
     }
   if(execution_mode == SYMBOL_TRADE_EXECUTION_EXCHANGE)
     {
      selected = ORDER_FILLING_RETURN;
      return true;
     }
   return false; // MARKET may never use RETURN
  }

bool GGExecutionSelfCheck()
  {
   ENUM_ORDER_TYPE_FILLING fill = ORDER_FILLING_RETURN;
   if(!GGSelectFillingPolicy(SYMBOL_TRADE_EXECUTION_MARKET,
                            SYMBOL_FILLING_FOK, fill) || fill != ORDER_FILLING_FOK)
      return false;
   if(!GGSelectFillingPolicy(SYMBOL_TRADE_EXECUTION_MARKET,
                            SYMBOL_FILLING_IOC, fill) || fill != ORDER_FILLING_IOC)
      return false;
   if(GGSelectFillingPolicy(SYMBOL_TRADE_EXECUTION_MARKET, 0, fill)) return false;
   if(!GGSelectFillingPolicy(SYMBOL_TRADE_EXECUTION_MARKET,
                            SYMBOL_FILLING_FOK | SYMBOL_FILLING_IOC, fill) ||
      fill != ORDER_FILLING_FOK) return false;
   if(!GGSelectFillingPolicy(SYMBOL_TRADE_EXECUTION_EXCHANGE,
                            SYMBOL_FILLING_FOK, fill) || fill != ORDER_FILLING_FOK)
      return false;
   if(!GGSelectFillingPolicy(SYMBOL_TRADE_EXECUTION_EXCHANGE,
                            SYMBOL_FILLING_IOC, fill) || fill != ORDER_FILLING_IOC)
      return false;
   if(!GGSelectFillingPolicy(SYMBOL_TRADE_EXECUTION_EXCHANGE, 0, fill) ||
      fill != ORDER_FILLING_RETURN) return false;
   if(GGDemoLiveAllowed(GG_EXECUTION_DEMO_LIVE, ACCOUNT_TRADE_MODE_REAL) ||
      GGDemoLiveAllowed(GG_EXECUTION_DEMO_LIVE, ACCOUNT_TRADE_MODE_CONTEST) ||
      !GGDemoLiveAllowed(GG_EXECUTION_DEMO_LIVE, ACCOUNT_TRADE_MODE_DEMO) ||
      GGSignalAgeValid(100, 161, 60) || !GGSignalAgeValid(100, 160, 60))
      return false;
   GoldGuardRuntimeState state;
   GoldGuardResetRuntimeState(state);
   if(GGExecutionIdentityUsed(state, "XAUUSD", 77, 100, GG_SIGNAL_LONG))
      return false;
   state.executionAttempted = true;
   state.lastExecutionSymbol = "XAUUSD";
   state.lastExecutionMagic = 77;
   state.lastExecutionSignalBarTime = 100;
   state.lastExecutionDirection = GG_SIGNAL_LONG;
   return GGExecutionIdentityUsed(state, "XAUUSD", 77, 100, GG_SIGNAL_LONG) &&
          !GGExecutionIdentityUsed(state, "XAUUSD", 77, 101, GG_SIGNAL_LONG);
  }

bool GGReadExecutionRules(const string symbol, GGExecutionSymbolRules &rules,
                          GoldGuardLogger &logger)
  {
   ZeroMemory(rules);
   ResetLastError();
   if(!SymbolInfoInteger(symbol, SYMBOL_ORDER_MODE, rules.orderMode) ||
      !SymbolInfoInteger(symbol, SYMBOL_TRADE_MODE, rules.tradeMode) ||
      !SymbolInfoInteger(symbol, SYMBOL_TRADE_EXEMODE, rules.executionMode) ||
      !SymbolInfoInteger(symbol, SYMBOL_FILLING_MODE, rules.fillingMode) ||
      !SymbolInfoInteger(symbol, SYMBOL_TRADE_STOPS_LEVEL, rules.stopsLevel) ||
      !SymbolInfoInteger(symbol, SYMBOL_TRADE_FREEZE_LEVEL, rules.freezeLevel) ||
      !SymbolInfoDouble(symbol, SYMBOL_POINT, rules.point) ||
      !SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE, rules.tickSize) ||
      !SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN, rules.volumeMin) ||
      !SymbolInfoDouble(symbol, SYMBOL_VOLUME_MAX, rules.volumeMax) ||
      !SymbolInfoDouble(symbol, SYMBOL_VOLUME_STEP, rules.volumeStep))
     {
      logger.Warning("Execution symbol rules unavailable; error=" +
                     IntegerToString(GetLastError()));
      return false;
     }
   return MathIsValidNumber(rules.point) && rules.point > 0.0 &&
          MathIsValidNumber(rules.tickSize) && rules.tickSize > 0.0 &&
          MathIsValidNumber(rules.volumeMin) && rules.volumeMin > 0.0 &&
          MathIsValidNumber(rules.volumeMax) && rules.volumeMax >= rules.volumeMin &&
          MathIsValidNumber(rules.volumeStep) && rules.volumeStep > 0.0 &&
          rules.stopsLevel >= 0 && rules.freezeLevel >= 0;
  }

bool GGExecutionDirectionAllowed(const long trade_mode,
                                 const ENUM_GG_SIGNAL_DIRECTION direction)
  {
   if(trade_mode == SYMBOL_TRADE_MODE_FULL) return true;
   if(trade_mode == SYMBOL_TRADE_MODE_LONGONLY)
      return direction == GG_SIGNAL_LONG;
   if(trade_mode == SYMBOL_TRADE_MODE_SHORTONLY)
      return direction == GG_SIGNAL_SHORT;
   return false;
  }

void GGRefreshExecutionReadiness(const string symbol,
                                 const GGExecutionConfig &config,
                                 GoldGuardRuntimeState &state,
                                 GoldGuardLogger &logger)
  {
   if(!state.executionEngineChecked)
      state.executionConfigValid = GGValidExecutionConfig(config) &&
                                   GGExecutionSelfCheck();
   state.executionEngineChecked = true;
   state.executionEngineReady = false;
   if(!state.executionConfigValid || !state.environmentReady ||
      !state.marketDataReady) return;
   if(config.mode == GG_EXECUTION_DEMO_LIVE &&
      AccountInfoInteger(ACCOUNT_TRADE_MODE) != ACCOUNT_TRADE_MODE_DEMO) return;
   GGExecutionSymbolRules rules;
   if(!GGReadExecutionRules(symbol, rules, logger) ||
      (rules.orderMode & SYMBOL_ORDER_MARKET) == 0 ||
      (rules.orderMode & SYMBOL_ORDER_SL) == 0 ||
      (rules.orderMode & SYMBOL_ORDER_TP) == 0 ||
      (rules.tradeMode != SYMBOL_TRADE_MODE_FULL &&
       rules.tradeMode != SYMBOL_TRADE_MODE_LONGONLY &&
       rules.tradeMode != SYMBOL_TRADE_MODE_SHORTONLY)) return;
   ENUM_ORDER_TYPE_FILLING filling;
   if(!GGSelectFillingPolicy(rules.executionMode, rules.fillingMode,
                             filling)) return;
   state.executionEngineReady = true;
  }

bool GGValidateExecutionPlan(const string symbol,
                             const GGStrategySignal &signal,
                             const GGExecutionConfig &config,
                             const GoldGuardRuntimeState &state,
                             const MqlTick &tick,
                             const GGRiskDecision &risk,
                             const double target,
                             GGExecutionSymbolRules &rules,
                             ENUM_ORDER_TYPE_FILLING &filling,
                             GGExecutionResult &result,
                             GoldGuardLogger &logger)
  {
   result.reason = GG_EXECUTION_REJECT_INVALID_CONFIG;
   if(!state.executionConfigValid || !GGValidExecutionConfig(config)) return false;
   if(!state.environmentReady || !GGCurrentPermissionsValid())
     {
      result.reason = GG_EXECUTION_REJECT_ENVIRONMENT_NOT_READY;
      return false;
     }
   if(!state.marketDataReady)
     {
      result.reason = GG_EXECUTION_REJECT_MARKET_DATA_NOT_READY;
      return false;
     }
   if(!state.filterEngineReady)
     {
      result.reason = GG_EXECUTION_REJECT_FILTER_ENGINE_NOT_READY;
      return false;
     }
   if(!state.riskEngineReady || !risk.approved)
     {
      result.reason = GG_EXECUTION_REJECT_RISK_ENGINE_NOT_READY;
      return false;
     }
   if(!state.strategyEngineReady)
     {
      result.reason = GG_EXECUTION_REJECT_STRATEGY_ENGINE_NOT_READY;
      return false;
     }
   ResetLastError();
   const long account_mode = AccountInfoInteger(ACCOUNT_TRADE_MODE);
   if(GetLastError() != 0 ||
      !GGDemoLiveAllowed(config.mode, (ENUM_ACCOUNT_TRADE_MODE)account_mode))
     {
      result.reason = GG_EXECUTION_REJECT_NOT_DEMO;
      return false;
     }
   const datetime now = TimeCurrent();
   if(!GGSignalAgeValid(signal.generatedAtServer, now,
                        config.maxSignalAgeSeconds))
     {
      result.reason = GG_EXECUTION_REJECT_STALE_SIGNAL;
      return false;
     }
   if(signal.direction != GG_SIGNAL_LONG && signal.direction != GG_SIGNAL_SHORT)
     {
      result.reason = GG_EXECUTION_REJECT_INVALID_DIRECTION;
      return false;
     }
   if(!GGExecutionTickValid(tick, now, config.maxSignalAgeSeconds))
     {
      result.reason = GG_EXECUTION_REJECT_INVALID_TICK;
      return false;
     }
   if(!GGReadExecutionRules(symbol, rules, logger))
     {
      result.reason = GG_EXECUTION_REJECT_MARKET_ORDERS_NOT_ALLOWED;
      return false;
     }
   if((rules.orderMode & SYMBOL_ORDER_MARKET) == 0 ||
      (rules.orderMode & SYMBOL_ORDER_SL) == 0 ||
      (rules.orderMode & SYMBOL_ORDER_TP) == 0)
     {
      result.reason = GG_EXECUTION_REJECT_MARKET_ORDERS_NOT_ALLOWED;
      return false;
     }
   if(!GGExecutionDirectionAllowed(rules.tradeMode, signal.direction))
     {
      result.reason = GG_EXECUTION_REJECT_DIRECTION_NOT_ALLOWED;
      return false;
     }
   if(!GGSelectFillingPolicy(rules.executionMode, rules.fillingMode, filling))
     {
      result.reason = GG_EXECUTION_REJECT_FILL_POLICY_UNAVAILABLE;
      return false;
     }
   const double volume = risk.finalVolume;
   const double steps = (volume - rules.volumeMin) / rules.volumeStep;
   if(!MathIsValidNumber(volume) || volume < rules.volumeMin - 1e-10 ||
      volume > rules.volumeMax + 1e-10 ||
      !MathIsValidNumber(steps) || MathAbs(steps - MathRound(steps)) > 1e-7)
     {
      result.reason = GG_EXECUTION_REJECT_INVALID_VOLUME;
      return false;
     }
   const double entry = signal.direction == GG_SIGNAL_LONG ? tick.ask : tick.bid;
   const double stop = signal.stopLossPrice;
   const double minimum_distance =
      (double)MathMax(rules.stopsLevel, rules.freezeLevel) * rules.point;
   if(!MathIsValidNumber(stop) || stop <= 0.0 ||
      !GGAlignedToTick(stop, rules.tickSize) ||
      (signal.direction == GG_SIGNAL_LONG &&
       (stop >= entry || stop > tick.bid - minimum_distance + 1e-9)) ||
      (signal.direction == GG_SIGNAL_SHORT &&
       (stop <= entry || stop < tick.ask + minimum_distance - 1e-9)))
     {
      result.reason = GG_EXECUTION_REJECT_INVALID_STOP;
      return false;
     }
   if(!MathIsValidNumber(target) || target <= 0.0 ||
      !GGAlignedToTick(target, rules.tickSize) ||
      (signal.direction == GG_SIGNAL_LONG &&
       (target <= entry || target < tick.bid + minimum_distance - 1e-9)) ||
      (signal.direction == GG_SIGNAL_SHORT &&
       (target >= entry || target > tick.ask - minimum_distance + 1e-9)))
     {
      result.reason = GG_EXECUTION_REJECT_INVALID_TARGET;
      return false;
     }
   const double risk_distance = MathAbs(entry - stop);
   const double reward_distance = MathAbs(target - entry);
   if(risk_distance <= 0.0 || !MathIsValidNumber(risk_distance) ||
      !MathIsValidNumber(reward_distance) ||
      reward_distance / risk_distance + 1e-9 < signal.suggestedRiskReward)
     {
      result.reason = GG_EXECUTION_REJECT_INVALID_TARGET;
      return false;
     }
   result.reason = GG_EXECUTION_OK;
   return true;
  }

#endif
