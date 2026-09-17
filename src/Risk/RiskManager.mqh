#ifndef GOLDGUARD_RISK_MANAGER_MQH
#define GOLDGUARD_RISK_MANAGER_MQH

bool GGReadAccountRiskMoney(double &balance, double &equity,
                            GoldGuardLogger &logger, const bool log_errors = true)
  {
   ResetLastError();
   balance = AccountInfoDouble(ACCOUNT_BALANCE);
   const int balance_error = GetLastError();
   ResetLastError();
   equity = AccountInfoDouble(ACCOUNT_EQUITY);
   const int equity_error = GetLastError();
   if(balance_error != 0 || equity_error != 0 ||
      !MathIsValidNumber(balance) || !MathIsValidNumber(equity) ||
      balance <= 0.0 || equity <= 0.0)
     {
      if(log_errors)
         logger.Warning("Risk account balance/equity unavailable or invalid; errors " +
                        IntegerToString(balance_error) + "/" +
                        IntegerToString(equity_error));
      return false;
     }
   return true;
  }

bool GGCurrentPermissionsValid()
  {
   return TerminalInfoInteger(TERMINAL_CONNECTED) != 0 &&
          TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) != 0 &&
          MQLInfoInteger(MQL_TRADE_ALLOWED) != 0 &&
          AccountInfoInteger(ACCOUNT_TRADE_ALLOWED) != 0 &&
          AccountInfoInteger(ACCOUNT_TRADE_EXPERT) != 0;
  }

void GGMonitorRisk(const GGRiskConfig &config, const ulong magic,
                   GoldGuardRuntimeState &state,
                   GGRiskHistorySnapshot &history,
                   GGRiskSnapshot &snapshot,
                   const bool force_history,
                   GoldGuardLogger &logger)
  {
   const bool was_ready = state.riskEngineReady;
   state.riskEngineReady = false;
   if(!state.riskConfigValid) return;
   double balance = 0.0, equity = 0.0;
   const datetime local_now = TimeLocal();
   const bool log_error = state.lastRiskWarningTime == 0 ||
                          local_now - state.lastRiskWarningTime >= 60;
   if(!GGReadAccountRiskMoney(balance, equity, logger, log_error))
     {
      if(log_error) state.lastRiskWarningTime = local_now;
      return;
     }
   if(equity > state.runtimePeakEquity)
      state.runtimePeakEquity = equity;
   if(state.runtimePeakEquity <= 0.0) return;
   state.currentDrawdownPercent =
      MathMax(0.0, (state.runtimePeakEquity - equity) /
                    state.runtimePeakEquity * 100.0);
   if(GGDrawdownExceeded(state.currentDrawdownPercent, config.drawdownPercent))
     {
      if(!state.drawdownBreached)
         logger.Warning("Runtime drawdown limit breached; latched until EA removal");
      state.drawdownBreached = true;
     }

   const datetime now = TimeCurrent();
   datetime day_start = 0, week_start = 0;
   if(!GGRiskPeriodStarts(now, day_start, week_start))
     {
      history.valid = false;
      if(log_error)
        {
         logger.Warning("Risk server time unavailable");
         state.lastRiskWarningTime = local_now;
        }
      return;
     }
   const bool day_changed = state.currentRiskDay != day_start;
   const bool week_changed = state.currentRiskWeek != week_start;
   if(day_changed)
     {
      state.currentRiskDay = day_start;
      state.dailyLossBreached = false;
     }
   if(week_changed)
     {
      state.currentRiskWeek = week_start;
      state.weeklyLossBreached = false;
     }
   if(force_history || day_changed || week_changed ||
      state.lastRiskHistoryRefresh == 0 ||
      now - state.lastRiskHistoryRefresh >= 60)
     {
      state.lastRiskHistoryRefresh = now;
      GGReadRiskHistory(magic, history, logger);
     }
   ZeroMemory(snapshot);
   snapshot.balance = balance;
   snapshot.equity = equity;
   snapshot.riskBase = MathMin(balance, equity);
   snapshot.runtimePeakEquity = state.runtimePeakEquity;
   snapshot.drawdownPercent = state.currentDrawdownPercent;
   snapshot.historyValid = history.valid;
   if(!history.valid) return;
   snapshot.dailyNetPnl = history.dailyNetPnl;
   snapshot.weeklyNetPnl = history.weeklyNetPnl;
   snapshot.dailyLossLimit = snapshot.riskBase * config.dailyLossPercent / 100.0;
   snapshot.weeklyLossLimit = snapshot.riskBase * config.weeklyLossPercent / 100.0;
   snapshot.consecutiveLosses = history.consecutiveLosses;
   snapshot.tradesToday = history.tradesToday;
   snapshot.openGoldGuardPositions = history.openGoldGuardPositions;
   if(GGDailyLossExceeded(snapshot.dailyNetPnl, snapshot.dailyLossLimit))
     {
      if(!state.dailyLossBreached)
         logger.Warning("Daily GoldGuard realized-loss guard breached for server day");
      state.dailyLossBreached = true;
     }
   if(GGWeeklyLossExceeded(snapshot.weeklyNetPnl, snapshot.weeklyLossLimit))
     {
      if(!state.weeklyLossBreached)
         logger.Warning("Weekly GoldGuard realized-loss guard breached for server week");
      state.weeklyLossBreached = true;
     }
   state.riskEngineReady = state.environmentReady && GGCurrentPermissionsValid() &&
                           state.marketDataReady &&
                           state.riskConfigValid && history.valid;
   if(state.riskEngineReady != was_ready)
      logger.Info("Risk Engine Ready: " + (state.riskEngineReady ? "YES" : "NO"));
  }

void GGLogRiskReport(const GGRiskConfig &config,
                     const GoldGuardRuntimeState &state,
                     const GGRiskSnapshot &snapshot,
                     GoldGuardLogger &logger)
  {
   logger.Info("===== GoldGuard Risk Engine =====");
   logger.Info("Risk Per Trade: " + (string)config.riskPercent + "%");
   logger.Info("Max Daily Loss: " + (string)config.dailyLossPercent + "%");
   logger.Info("Max Weekly Loss: " + (string)config.weeklyLossPercent + "%");
   logger.Info("Max Drawdown: " + (string)config.drawdownPercent + "%");
   logger.Info("Max Consecutive Losses: " + IntegerToString(config.maxConsecutiveLosses));
   logger.Info("Max Trades Per Day: " + IntegerToString(config.maxTradesPerDay));
   logger.Info("Max Open Positions: " + IntegerToString(config.maxOpenPositions));
   if(snapshot.historyValid)
     {
      logger.Info("Balance: " + (string)snapshot.balance);
      logger.Info("Equity: " + (string)snapshot.equity);
      logger.Info("Risk Base: " + (string)snapshot.riskBase);
      logger.Info("Runtime Peak Equity: " + (string)snapshot.runtimePeakEquity);
      logger.Info("Current Drawdown: " + (string)snapshot.drawdownPercent + "%");
      logger.Info("Daily Net P/L: " + (string)snapshot.dailyNetPnl);
      logger.Info("Daily Loss Limit: " + (string)snapshot.dailyLossLimit);
      logger.Info("Weekly Net P/L: " + (string)snapshot.weeklyNetPnl);
      logger.Info("Weekly Loss Limit: " + (string)snapshot.weeklyLossLimit);
      logger.Info("Consecutive Losses Today: " +
                  IntegerToString(snapshot.consecutiveLosses));
      logger.Info("Trades Today: " + IntegerToString(snapshot.tradesToday));
      logger.Info("Open GoldGuard Positions: " +
                  IntegerToString(snapshot.openGoldGuardPositions));
     }
   logger.Info("Risk History Valid: " + (snapshot.historyValid ? "YES" : "NO"));
   logger.Info("Risk Engine Ready: " + (state.riskEngineReady ? "YES" : "NO"));
   logger.Info("Trading remains unimplemented.");
  }

void GGInitializeRiskManager(const GGRiskConfig &config, const ulong magic,
                             GoldGuardRuntimeState &state,
                             GGRiskHistorySnapshot &history,
                             GGRiskSnapshot &snapshot,
                             GoldGuardLogger &logger)
  {
   state.riskEngineChecked = true;
   state.riskConfigValid = GGValidRiskConfig(config) && magic > 0;
   if(!state.riskConfigValid)
     {
      logger.Error("Risk configuration invalid; engine fails closed");
      GGLogRiskReport(config, state, snapshot, logger);
      return;
     }
   if(!GGCheckRiskGuardMath())
     {
      state.riskConfigValid = false;
      logger.Error("Risk guard self-check failed; engine fails closed");
      GGLogRiskReport(config, state, snapshot, logger);
      return;
     }
   double balance = 0.0, equity = 0.0;
   if(GGReadAccountRiskMoney(balance, equity, logger))
      state.runtimePeakEquity = MathMax(balance, equity);
   GGMonitorRisk(config, magic, state, history, snapshot, true, logger);
   GGLogRiskReport(config, state, snapshot, logger);
  }

// The only decision entry point. It calculates a hypothetical size and never
// submits, modifies, or closes an order or position.
bool GGEvaluateRisk(const GGRiskCandidate &candidate,
                    const GGRiskConfig &config, const ulong magic,
                    GoldGuardRuntimeState &state,
                    GGRiskHistorySnapshot &history,
                    GGRiskSnapshot &snapshot,
                    GGRiskDecision &decision,
                    GoldGuardLogger &logger)
  {
   ZeroMemory(decision);
   decision.reason = GG_RISK_REJECT_INVALID_CONFIG;
   if(!state.riskConfigValid || !GGValidRiskConfig(config)) return false;
   if(!state.environmentReady || !GGCurrentPermissionsValid())
     {
      decision.reason = GG_RISK_REJECT_ENVIRONMENT_NOT_READY;
      return false;
     }
   if(!state.marketDataReady)
     {
      decision.reason = GG_RISK_REJECT_MARKET_DATA_NOT_READY;
      return false;
     }
   double current_balance = 0.0, current_equity = 0.0;
   if(!GGReadAccountRiskMoney(current_balance, current_equity, logger))
     {
      decision.reason = GG_RISK_REJECT_INVALID_EQUITY;
      return false;
     }
   GGMonitorRisk(config, magic, state, history, snapshot, true, logger);
   if(!history.valid || !state.riskEngineReady)
     {
      decision.reason = GG_RISK_REJECT_HISTORY_UNAVAILABLE;
      return false;
     }
   decision.accountEquity = snapshot.equity;
   decision.dailyNetPnl = snapshot.dailyNetPnl;
   decision.weeklyNetPnl = snapshot.weeklyNetPnl;
   decision.currentDrawdownPercent = snapshot.drawdownPercent;
   decision.consecutiveLosses = snapshot.consecutiveLosses;
   decision.tradesToday = snapshot.tradesToday;
   decision.openGoldGuardPositions = snapshot.openGoldGuardPositions;
   if(state.drawdownBreached)
     {
      decision.reason = GG_RISK_REJECT_DRAWDOWN_LIMIT;
      return false;
     }
   if(state.dailyLossBreached)
     {
      decision.reason = GG_RISK_REJECT_DAILY_LOSS_LIMIT;
      return false;
     }
   if(state.weeklyLossBreached)
     {
      decision.reason = GG_RISK_REJECT_WEEKLY_LOSS_LIMIT;
      return false;
     }
   if(GGConsecutiveLossLimitExceeded(snapshot.consecutiveLosses,
                                     config.maxConsecutiveLosses))
     {
      decision.reason = GG_RISK_REJECT_CONSECUTIVE_LOSS_LIMIT;
      return false;
     }
   if(GGMaxTradesExceeded(snapshot.tradesToday, config.maxTradesPerDay))
     {
      decision.reason = GG_RISK_REJECT_MAX_TRADES_PER_DAY;
      return false;
     }
   if(GGMaxOpenPositionsExceeded(snapshot.openGoldGuardPositions,
                                 config.maxOpenPositions))
     {
      decision.reason = GG_RISK_REJECT_MAX_OPEN_POSITIONS;
      return false;
     }
   decision.allowedRiskMoney = snapshot.equity * config.riskPercent / 100.0;
   const double daily_remaining = snapshot.dailyLossLimit +
                                  MathMin(snapshot.dailyNetPnl, 0.0);
   const double weekly_remaining = snapshot.weeklyLossLimit +
                                   MathMin(snapshot.weeklyNetPnl, 0.0);
   const double drawdown_remaining =
      state.runtimePeakEquity * config.drawdownPercent / 100.0 -
      (state.runtimePeakEquity - snapshot.equity);
   decision.effectiveRiskMoney = MathMin(decision.allowedRiskMoney,
      MathMin(daily_remaining, MathMin(weekly_remaining, drawdown_remaining)));
   if(!MathIsValidNumber(decision.effectiveRiskMoney) ||
      decision.effectiveRiskMoney <= 0.0)
     {
      decision.reason = GG_RISK_REJECT_DRAWDOWN_LIMIT;
      return false;
     }
   return GGSizeHypotheticalPosition(candidate, decision.effectiveRiskMoney,
                                     snapshot.equity, config.riskPercent,
                                     decision, logger);
  }

void GGMaybeRunRiskDiagnostic(const bool enabled, const string symbol,
                              const GGRiskConfig &config, const ulong magic,
                              GoldGuardRuntimeState &state,
                              GGRiskHistorySnapshot &history,
                              GGRiskSnapshot &snapshot,
                              GoldGuardLogger &logger)
  {
   if(!enabled || state.riskDiagnosticPerformed ||
      !state.environmentReady || !state.marketDataReady ||
      !state.riskEngineReady) return;
   state.riskDiagnosticPerformed = true;
   logger.Debug("SYNTHETIC RISK DIAGNOSTIC — NOT A TRADING SIGNAL — NO ORDER WILL BE SENT");
   MqlTick tick;
   MqlRates closed;
   int error = 0;
   if(!GGGetCurrentTick(symbol, tick, error) ||
      !GGGetLatestClosedBar(symbol, GG_ENTRY_TIMEFRAME, closed, error) ||
      closed.low >= tick.ask)
     {
      logger.Debug("Synthetic BUY candidate unavailable; no risk decision requested");
      return;
     }
   GGRiskCandidate candidate;
   candidate.symbol = symbol;
   candidate.orderType = ORDER_TYPE_BUY;
   candidate.entryPrice = tick.ask;
   candidate.stopLossPrice = closed.low;
   GGRiskDecision decision;
   GGEvaluateRisk(candidate, config, magic, state, history, snapshot,
                  decision, logger);
   logger.Debug("Direction: BUY; Entry: " + (string)candidate.entryPrice +
                "; Stop: " + (string)candidate.stopLossPrice);
   logger.Debug("Equity: " + (string)decision.accountEquity +
                "; Risk Percent: " + (string)config.riskPercent +
                "; Allowed Risk Money: " + (string)decision.allowedRiskMoney +
                "; Effective Guard Budget: " + (string)decision.effectiveRiskMoney);
   logger.Debug("Broker Volume Min/Max/Step: " +
                (string)decision.brokerVolumeMin + "/" +
                (string)decision.brokerVolumeMax + "/" +
                (string)decision.brokerVolumeStep);
   logger.Debug("Raw Volume: " + (string)decision.rawVolume +
                "; Final Volume: " + (string)decision.finalVolume);
   logger.Debug("Estimated Loss Money: " + (string)decision.estimatedLossMoney +
                "; Estimated Risk Percent: " + (string)decision.estimatedRiskPercent);
   logger.Debug("Decision: " + (decision.approved ? "APPROVED" : "REJECTED") +
                "; Reason: " + GGRiskReasonText(decision.reason));
  }

#endif
