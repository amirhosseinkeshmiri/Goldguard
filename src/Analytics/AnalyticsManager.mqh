#ifndef GOLDGUARD_ANALYTICS_MANAGER_MQH
#define GOLDGUARD_ANALYTICS_MANAGER_MQH

struct GGAnalyticsManager
  {
   GGAnalyticsConfig config;
   GGJournalSession journal;
   GGPerformanceMetrics metrics;
   bool configValid;
   ulong pendingIds[];
   ulong finalizedIds[];
   GGJournalRow eventQueue[];
   bool eventQueueOverflowed;
   datetime lastPendingAttempt;
  };

bool GGAnalyticsHasId(const ulong &ids[], const ulong id)
  {
   for(int i = 0; i < ArraySize(ids); i++)
      if(ids[i] == id) return true;
   return false;
  }

void GGAnalyticsQueuePosition(GGAnalyticsManager &manager, const ulong id)
  {
   if(id == 0 || GGAnalyticsHasId(manager.pendingIds, id) ||
      GGAnalyticsHasId(manager.finalizedIds, id)) return;
   const int size = ArraySize(manager.pendingIds);
   if(ArrayResize(manager.pendingIds, size + 1) == size + 1)
      manager.pendingIds[size] = id;
  }

void GGAnalyticsEmit(GGAnalyticsManager &manager, GGJournalRow &row,
                     GoldGuardRuntimeState &state, GoldGuardLogger &logger)
  {
   if(!manager.configValid || !manager.config.enabled) return;
   if(!manager.journal.writesAllowed ||
      manager.config.journalMode == GG_JOURNAL_DISABLED ||
      !manager.journal.eventHealthy) return;
   if(row.eventType == GG_EVENT_STRATEGY_EVALUATION &&
      manager.config.journalMode != GG_JOURNAL_FULL_RESEARCH) return;
   if(row.serverTime <= 0) row.serverTime = TimeCurrent();
   const int size = ArraySize(manager.eventQueue);
   if(size >= 10000 || ArrayResize(manager.eventQueue, size + 1) != size + 1)
     {
      state.journalWriteFailures++;
      state.analyticsReady = false;
      if(!manager.eventQueueOverflowed)
        {
         logger.Warning("Analytics event queue full; event omitted; trading decisions unchanged");
         manager.eventQueueOverflowed = true;
        }
      return;
     }
   manager.eventQueue[size] = row;
  }

void GGAnalyticsDrainEvents(GGAnalyticsManager &manager,
                            GoldGuardRuntimeState &state,
                            GoldGuardLogger &logger)
  {
   for(int i = 0; i < ArraySize(manager.eventQueue); i++)
     {
      if(!GGJournalWriteEvent(manager.journal,
                              manager.config.journalMode,
                              manager.eventQueue[i], state, logger)) break;
     }
   ArrayResize(manager.eventQueue, 0);
  }

string GGAnalyticsOptional(const bool valid, const double value,
                           const int digits=4)
  {
   return valid ? GGJournalNumber(value, digits) : "N/A";
  }

void GGAnalyticsPrintSummary(const GGPerformanceMetrics &metrics,
                             const GoldGuardRuntimeState &state,
                             GoldGuardLogger &logger)
  {
   if(!metrics.valid) return;
   logger.Info("===== GoldGuard Performance Summary: SELECTED HISTORICAL GOLDGUARD TRADES =====");
   logger.Info("Closed Trades/Wins/Losses/Breakevens: " +
      IntegerToString(metrics.totalClosedTrades) + "/" +
      IntegerToString(metrics.wins) + "/" +
      IntegerToString(metrics.losses) + "/" +
      IntegerToString(metrics.breakevens) +
      "; Win Rate: " +
      (metrics.winRateValid ? GGJournalNumber(metrics.winRate, 2) + "%" : "N/A"));
   logger.Info("Net/Gross Profit/Gross Loss: " +
      GGJournalNumber(metrics.netProfit, 2) + "/" +
      GGJournalNumber(metrics.grossProfit, 2) + "/" +
      GGJournalNumber(metrics.grossLoss, 2));
   logger.Info("Average Trade/Win/Loss: " +
      GGAnalyticsOptional(metrics.totalClosedTrades > 0,
                          metrics.averageTrade, 2) + "/" +
      GGAnalyticsOptional(metrics.averageWinValid, metrics.averageWin, 2) + "/" +
      GGAnalyticsOptional(metrics.averageLossValid, metrics.averageLoss, 2));
   logger.Info("Profit Factor/Payoff Ratio: " +
      GGAnalyticsOptional(metrics.profitFactorValid,
                          metrics.profitFactor) + "/" +
      GGAnalyticsOptional(metrics.payoffRatioValid,
                          metrics.payoffRatio));
   logger.Info("Max Consecutive Wins/Losses/Current Completed-Trade Streak: " +
      IntegerToString(metrics.maxConsecutiveWins) + "/" +
      IntegerToString(metrics.maxConsecutiveLosses) + "/" +
      IntegerToString(metrics.currentStreak));
   logger.Info("Max Closed-Trade Drawdown Money: " +
      GGJournalNumber(metrics.maxClosedTradeDrawdownMoney, 2) +
      "; Runtime Account Drawdown % (CURRENT SESSION): " +
      GGJournalNumber(state.currentDrawdownPercent, 2));
   logger.Info("R Sample Count/Average/Best/Worst: " +
      IntegerToString(metrics.rSampleCount) + "/" +
      GGAnalyticsOptional(metrics.rMetricsValid, metrics.averageR) + "/" +
      GGAnalyticsOptional(metrics.rMetricsValid, metrics.bestR) + "/" +
      GGAnalyticsOptional(metrics.rMetricsValid, metrics.worstR));
   logger.Info("This summary is descriptive historical data only.");
  }

void GGAnalyticsPrintFunnel(const GoldGuardRuntimeState &state,
                            GoldGuardLogger &logger)
  {
   const ulong signals = state.longSignals + state.shortSignals;
   const ulong filter_passed = signals >= state.filterRejectedSignals ?
      signals - state.filterRejectedSignals : 0;
   logger.Info("===== GoldGuard Pipeline: CURRENT SESSION =====");
   logger.Info("Evaluations/Long/Short/Total Signals: " +
      (string)state.strategyEvaluations + "/" + (string)state.longSignals +
      "/" + (string)state.shortSignals + "/" + (string)signals);
   logger.Info("Filter Rejected/Risk Rejected/Risk Approved/Execution Candidates: " +
      (string)state.filterRejectedSignals + "/" +
      (string)state.riskRejectedSignals + "/" +
      (string)state.riskApprovedSignals + "/" +
      (string)state.executionCandidates);
   logger.Info("Order Checks/Passed/Rejected/Send Attempts/Executed/Partial/Server Rejected: " +
      (string)state.orderChecks + "/" + (string)state.orderCheckPassed +
      "/" + (string)state.orderCheckRejected + "/" +
      (string)state.orderSendAttempts + "/" +
      (string)state.ordersExecuted + "/" + (string)state.partialFills +
      "/" + (string)state.serverRejectedExecutions);
   logger.Info("Positions Recovered/Break-Even Applied/Trailing Applied: " +
      (string)state.positionsRecovered + "/" +
      (string)state.breakEvenApplied + "/" +
      (string)state.trailingApplied);
   logger.Info("Signal/Filter Rejection/Risk Rejection/Execution Rates (%): " +
      GGAnalyticsOptional(state.strategyEvaluations > 0,
         state.strategyEvaluations > 0 ?
         100.0 * signals / state.strategyEvaluations : 0.0, 2) + "/" +
      GGAnalyticsOptional(signals > 0,
         signals > 0 ? 100.0 * state.filterRejectedSignals / signals : 0.0, 2) +
      "/" + GGAnalyticsOptional(filter_passed > 0,
         filter_passed > 0 ?
         100.0 * state.riskRejectedSignals / filter_passed : 0.0, 2) + "/" +
      GGAnalyticsOptional(state.riskApprovedSignals > 0,
         state.riskApprovedSignals > 0 ?
         100.0 * state.ordersExecuted / state.riskApprovedSignals : 0.0, 2));
  }

bool GGAnalyticsRefresh(GGAnalyticsManager &manager, const ulong magic,
                        GoldGuardRuntimeState &state,
                        GoldGuardLogger &logger)
  {
   if(!manager.config.enabled) return true;
   GGTradeLifecycle trades[];
   if(!GGCollectCompletedTrades(magic, manager.config.historyDays,
                                trades, logger))
     {
      state.analyticsRefreshFailures++;
      state.metricsHealthy = false;
      state.analyticsReady = false;
      logger.Warning("Analytics metrics refresh failed; trading decisions are unchanged");
      return false;
     }
   GGComputePerformance(trades, manager.metrics);
   state.analyticsRefreshes++;
   state.lastAnalyticsRefreshTime = TimeCurrent();
   state.metricsHealthy = true;
   state.analyticsReady = manager.configValid &&
      (!manager.journal.writesAllowed ||
       (manager.journal.eventHealthy && manager.journal.tradeHealthy));
   return true;
  }

bool GGAnalyticsInitialize(GGAnalyticsManager &manager,
                           const GGAnalyticsConfig &config,
                           const string symbol, const ulong magic,
                           const ENUM_GG_EXECUTION_MODE mode,
                           GoldGuardRuntimeState &state,
                           GoldGuardLogger &logger)
  {
   manager.config = config;
   manager.configValid = GGValidAnalyticsConfig(config) &&
                         GGMetricsSelfCheck();
   manager.journal.eventsHandle = INVALID_HANDLE;
   manager.journal.tradesHandle = INVALID_HANDLE;
   ArrayResize(manager.pendingIds, 0);
   ArrayResize(manager.finalizedIds, 0);
   ArrayResize(manager.eventQueue, 0);
   manager.eventQueueOverflowed = false;
   if(!manager.configValid)
      logger.Warning("Analytics configuration or synthetic metric self-check failed; observer disabled");
   else
     {
      GGJournalOpen(manager.journal, config, symbol, magic, mode,
                    state, logger);
      GGAnalyticsRefresh(manager, magic, state, logger);
     }
   logger.Info("===== GoldGuard Analytics =====");
   logger.Info("Analytics: " + (config.enabled ? "ENABLED" : "DISABLED") +
      "; Journal Mode: " + GGJournalModeText(config.journalMode));
   logger.Info("Strategy Tester Journal: " + (config.journalInTester ? "YES" : "NO") +
      "; Optimization Journal: " + (config.journalInOptimization ? "YES" : "NO"));
   logger.Info("History Range: " + (config.historyDays == 0 ? "ALL" :
      IntegerToString(config.historyDays) + " DAYS") +
      "; Session ID: " + manager.journal.id);
   logger.Info("Event Journal: " + (manager.journal.eventHealthy ? "READY" :
      manager.journal.writesAllowed ? "FAILED" : "DISABLED") +
      "; Trade Journal: " + (manager.journal.tradeHealthy ? "READY" :
      manager.journal.writesAllowed ? "FAILED" : "DISABLED") +
      "; Metrics: " + (!config.enabled ? "DISABLED" :
         state.metricsHealthy ? "READY" : "FAILED") +
      "; Analytics Ready: " + (state.analyticsReady ? "YES" : "NO"));
   if(config.enabled && manager.configValid)
     {
      GGJournalRow row;
      ZeroMemory(row);
      row.eventType = GG_EVENT_SESSION_START;
      row.symbol = symbol;
      row.executionMode = GGExecutionModeText(mode);
      GGAnalyticsEmit(manager, row, state, logger);
      GGAnalyticsPrintSummary(manager.metrics, state, logger);
     }
   return manager.configValid;
  }

void GGAnalyticsRecordEvaluation(GGAnalyticsManager &manager,
                                 const GGStrategyEvaluation &evaluation,
                                 const datetime bar_time,
                                 const string symbol,
                                 GoldGuardRuntimeState &state,
                                 GoldGuardLogger &logger)
  {
   if(manager.config.journalMode != GG_JOURNAL_FULL_RESEARCH) return;
   GGJournalRow row;
   ZeroMemory(row);
   row.eventType = GG_EVENT_STRATEGY_EVALUATION;
   row.symbol = symbol;
   row.timeframe = "M15";
   row.signalBarTime = bar_time;
   row.direction = evaluation.signalFound ?
      GGSignalText(evaluation.signal.direction) : "NONE";
   row.strategyReason = GGStrategyReasonText(evaluation.reason);
   row.h1Trend = GGTrendText(evaluation.trend.direction);
   row.note = "h1_close=" + GGJournalNumber(evaluation.trend.h1Close) +
      "|h1_fast_ema=" + GGJournalNumber(evaluation.trend.fastEma) +
      "|h1_slow_ema=" + GGJournalNumber(evaluation.trend.slowEma) +
      "|h1_atr=" + GGJournalNumber(evaluation.trend.atr) +
      "|separation_atr=" + GGJournalNumber(evaluation.trend.separationATR) +
      "|pullback_time=" + GGJournalTime(evaluation.pullback.pullbackBarTime) +
      "|confirmation_time=" + GGJournalTime(evaluation.pullback.confirmationBarTime) +
      "|m15_ema=" + GGJournalNumber(evaluation.pullback.confirmationEma) +
      "|m15_atr=" + GGJournalNumber(evaluation.pullback.confirmationAtr) +
      "|body_ratio=" + GGJournalNumber(evaluation.pullback.confirmationBodyRatio) +
      "|result=" + (evaluation.signalFound ? "SIGNAL" : "NO_SIGNAL");
   GGAnalyticsEmit(manager, row, state, logger);
  }

void GGAnalyticsRecordSignal(GGAnalyticsManager &manager,
                             const GGStrategySignal &signal,
                             const string symbol, const double entry,
                             const double target,
                             GoldGuardRuntimeState &state,
                             GoldGuardLogger &logger)
  {
   GGJournalRow row;
   ZeroMemory(row);
   row.eventType = signal.direction == GG_SIGNAL_LONG ?
      GG_EVENT_SIGNAL_LONG : GG_EVENT_SIGNAL_SHORT;
   row.symbol = symbol;
   row.timeframe = "M15";
   row.signalBarTime = signal.signalBarTime;
   row.direction = GGSignalText(signal.direction);
   row.strategyReason = signal.direction == GG_SIGNAL_LONG ?
      "SIGNAL_LONG" : "SIGNAL_SHORT";
   row.h1Trend = GGTrendText(signal.h1Trend);
   row.entryReference = GGJournalNumber(entry);
   row.stopLoss = GGJournalNumber(signal.stopLossPrice);
   row.target = GGJournalNumber(target);
   row.note = "h1_fast_ema=" + GGJournalNumber(signal.h1FastEma) +
      "|h1_slow_ema=" + GGJournalNumber(signal.h1SlowEma) +
      "|h1_atr=" + GGJournalNumber(signal.h1Atr) +
      "|m15_ema=" + GGJournalNumber(signal.m15Ema) +
      "|m15_atr=" + GGJournalNumber(signal.m15Atr) +
      "|body_ratio=" + GGJournalNumber(signal.confirmationBodyRatio);
   GGAnalyticsEmit(manager, row, state, logger);
  }

void GGAnalyticsRecordFilter(GGAnalyticsManager &manager,
                             const GGStrategySignal &signal,
                             const GGFilterDecision &decision,
                             const string symbol, const string stage,
                             GoldGuardRuntimeState &state,
                             GoldGuardLogger &logger)
  {
   GGJournalRow row;
   ZeroMemory(row);
   row.eventType = decision.passed ? GG_EVENT_FILTER_CHECK :
                                     GG_EVENT_FILTER_REJECTION;
   row.symbol = symbol;
   row.timeframe = "M15";
   row.signalBarTime = signal.signalBarTime;
   row.direction = GGSignalText(signal.direction);
   row.filterPass = decision.passed ? "PASS" : "REJECT";
   row.filterReason = GGFilterReasonText(decision.reason);
   row.note = "stage=" + stage +
      "|spread=" + GGJournalNumber(decision.currentSpreadPoints) +
      "|median_spread=" + GGJournalNumber(decision.medianSpreadPoints) +
      "|adaptive_limit=" + GGJournalNumber(decision.adaptiveSpreadLimitPoints) +
      "|session_open=" + (decision.brokerSessionOpen ? "YES" : "NO") +
      "|latest_tr=" + GGJournalNumber(decision.latestTrueRange) +
      "|median_tr=" + GGJournalNumber(decision.medianTrueRange) +
      "|volatility_ratio=" + GGJournalNumber(decision.volatilityRatio);
   GGAnalyticsEmit(manager, row, state, logger);
  }

void GGAnalyticsRecordRisk(GGAnalyticsManager &manager,
                           const GGStrategySignal &signal,
                           const GGRiskDecision &decision,
                           const string symbol, const string stage,
                           GoldGuardRuntimeState &state,
                           GoldGuardLogger &logger)
  {
   GGJournalRow row;
   ZeroMemory(row);
   row.eventType = decision.approved ? GG_EVENT_RISK_APPROVAL :
                                       GG_EVENT_RISK_REJECTION;
   row.symbol = symbol;
   row.timeframe = "M15";
   row.signalBarTime = signal.signalBarTime;
   row.direction = GGSignalText(signal.direction);
   row.riskApproved = decision.approved ? "APPROVED" : "REJECTED";
   row.riskReason = GGRiskReasonText(decision.reason);
   row.riskVolume = GGJournalNumber(decision.finalVolume);
   row.allowedRiskMoney = GGJournalNumber(decision.allowedRiskMoney, 2);
   row.estimatedLossMoney = GGJournalNumber(decision.estimatedLossMoney, 2);
   row.estimatedRiskPercent = GGJournalNumber(decision.estimatedRiskPercent, 6);
   row.note = "stage=" + stage +
      "|equity=" + GGJournalNumber(decision.accountEquity, 2) +
      "|raw_volume=" + GGJournalNumber(decision.rawVolume) +
      "|daily_net=" + GGJournalNumber(decision.dailyNetPnl, 2) +
      "|weekly_net=" + GGJournalNumber(decision.weeklyNetPnl, 2) +
      "|drawdown_pct=" + GGJournalNumber(decision.currentDrawdownPercent, 4) +
      "|consecutive_losses=" + IntegerToString(decision.consecutiveLosses) +
      "|trades_today=" + IntegerToString(decision.tradesToday) +
      "|open_positions=" + IntegerToString(decision.openGoldGuardPositions);
   GGAnalyticsEmit(manager, row, state, logger);
  }

void GGAnalyticsRecordExecution(GGAnalyticsManager &manager,
                                const GGStrategySignal &signal,
                                const GGExecutionResult &result,
                                const string symbol,
                                const ENUM_GG_EXECUTION_MODE mode,
                                GoldGuardRuntimeState &state,
                                GoldGuardLogger &logger)
  {
   GGJournalRow row;
   ZeroMemory(row);
   row.eventType = result.orderCheckCalled ? GG_EVENT_EXECUTION_CHECK :
                                             GG_EVENT_EXECUTION_RESULT;
   row.symbol = symbol;
   row.timeframe = "M15";
   row.signalBarTime = signal.signalBarTime;
   row.direction = GGSignalText(signal.direction);
   row.entryReference = GGJournalNumber(result.referencePrice);
   row.stopLoss = GGJournalNumber(result.requestedSL);
   row.target = GGJournalNumber(result.requestedTP);
   row.riskVolume = GGJournalNumber(result.requestedVolume);
   row.executionMode = GGExecutionModeText(mode);
   row.orderCheckRetcode = result.orderCheckCalled ?
      (string)result.checkRetcode : "";
   row.serverRetcode = result.orderSendCalled ? (string)result.serverRetcode : "";
   row.orderTicket = result.orderTicket > 0 ? (string)result.orderTicket : "";
   row.dealTicket = result.dealTicket > 0 ? (string)result.dealTicket : "";
   row.note = "reason=" + GGExecutionReasonText(result.reason) +
      "|signal_age_seconds=" + IntegerToString((int)(TimeCurrent() -
         signal.generatedAtServer)) +
      "|fill=" + (result.attempted ? EnumToString(result.filling) : "N/A") +
      "|order_check_called=" + (result.orderCheckCalled ? "YES" : "NO") +
      "|projected_margin=" + GGJournalNumber(result.projectedMargin, 2) +
      "|send_called=" + (result.orderSendCalled ? "YES" : "NO") +
      "|send_returned=" + (result.orderSendReturned ? "YES" : "NO") +
      "|request_id=" + (string)result.requestId +
      "|filled_volume=" + GGJournalNumber(result.filledVolume) +
      "|filled_price=" + GGJournalNumber(result.filledPrice) +
      "|broker_comment=" + result.brokerComment;
   GGAnalyticsEmit(manager, row, state, logger);
   if(result.orderCheckCalled)
     {
      row.eventType = GG_EVENT_EXECUTION_RESULT;
      GGAnalyticsEmit(manager, row, state, logger);
     }
  }

void GGAnalyticsRecordPosition(GGAnalyticsManager &manager,
                               const GGManagedPosition &position,
                               const ENUM_GG_JOURNAL_EVENT event_type,
                               GoldGuardRuntimeState &state,
                               GoldGuardLogger &logger)
  {
   GGJournalRow row;
   ZeroMemory(row);
   row.eventType = event_type;
   row.symbol = position.symbol;
   row.direction = GGPositionTypeText(position.type);
   row.positionTicket = (string)position.ticket;
   row.positionIdentifier = (string)position.identifier;
   row.entryReference = GGJournalNumber(position.openPrice);
   row.stopLoss = GGJournalNumber(position.currentSL);
   row.target = GGJournalNumber(position.currentTP);
   row.riskVolume = GGJournalNumber(position.volume);
   row.note = "initial_sl=" + GGJournalNumber(position.initialSL) +
      "|initial_tp=" + GGJournalNumber(position.initialTP) +
      "|initial_risk_distance=" + GGJournalNumber(position.initialRiskDistance) +
      "|recovered=" + (position.initialStateRecovered ? "YES" : "NO");
   GGAnalyticsEmit(manager, row, state, logger);
  }

void GGAnalyticsRecordStop(GGAnalyticsManager &manager,
                           const GGManagedPosition &before,
                           const GGManagedPosition &after,
                           const string status,
                           GoldGuardRuntimeState &state,
                           GoldGuardLogger &logger)
  {
   GGJournalRow row;
   ZeroMemory(row);
   row.eventType = GG_EVENT_SL_MODIFICATION;
   row.symbol = after.symbol;
   row.direction = GGPositionTypeText(after.type);
   row.positionTicket = (string)after.ticket;
   row.positionIdentifier = (string)after.identifier;
   row.stopLoss = GGJournalNumber(after.lastRequestedSL);
   row.target = GGJournalNumber(after.currentTP);
   row.note = "source=" + after.lastRequestedSource +
      "|status=" + status +
      "|old_sl=" + GGJournalNumber(before.currentSL) +
      "|proposed_sl=" + GGJournalNumber(after.lastRequestedSL) +
      "|authoritative_sl=" + GGJournalNumber(after.currentSL) +
      "|tp_preserved=" +
      (before.currentTP == after.currentTP ? "YES" : "NO");
   GGAnalyticsEmit(manager, row, state, logger);
  }

void GGAnalyticsObserveTransaction(GGAnalyticsManager &manager,
                                   const MqlTradeTransaction &trans,
                                   const ulong magic,
                                   const GGManagedPosition &managed[],
                                   GoldGuardRuntimeState &state,
                                   GoldGuardLogger &logger)
  {
   if(!manager.config.enabled || trans.type != TRADE_TRANSACTION_DEAL_ADD ||
      trans.deal == 0) return;
   if(!HistoryDealSelect(trans.deal)) return;
   const long type = HistoryDealGetInteger(trans.deal, DEAL_TYPE);
   if(!GGIsTradingDeal(type)) return;
   const ulong id = (ulong)HistoryDealGetInteger(trans.deal, DEAL_POSITION_ID);
   const ulong deal_magic = (ulong)HistoryDealGetInteger(trans.deal, DEAL_MAGIC);
   if(deal_magic != magic && GGFindManagedPosition(managed, id) < 0) return;
   GGJournalRow row;
   ZeroMemory(row);
   row.eventType = GG_EVENT_EXECUTION_RESULT;
   row.serverTime = (datetime)HistoryDealGetInteger(trans.deal, DEAL_TIME);
   row.symbol = HistoryDealGetString(trans.deal, DEAL_SYMBOL);
   row.positionIdentifier = (string)id;
   row.dealTicket = (string)trans.deal;
   row.direction = type == DEAL_TYPE_BUY ? "BUY" : "SELL";
   row.netPnl = GGJournalNumber(
      HistoryDealGetDouble(trans.deal, DEAL_PROFIT) +
      HistoryDealGetDouble(trans.deal, DEAL_COMMISSION) +
      HistoryDealGetDouble(trans.deal, DEAL_SWAP) +
      HistoryDealGetDouble(trans.deal, DEAL_FEE), 2);
   row.note = "deal_entry=" +
      (string)HistoryDealGetInteger(trans.deal, DEAL_ENTRY) +
      "|deal_reason=" + GGDealExitReasonText(
         HistoryDealGetInteger(trans.deal, DEAL_REASON));
   GGAnalyticsEmit(manager, row, state, logger);
   const long entry = HistoryDealGetInteger(trans.deal, DEAL_ENTRY);
   if(GGIsExitDeal(entry)) GGAnalyticsQueuePosition(manager, id);
  }

bool GGAnalyticsWriteTrade(GGAnalyticsManager &manager,
                           const GGTradeLifecycle &trade,
                           GoldGuardRuntimeState &state,
                           GoldGuardLogger &logger)
  {
   if(!manager.journal.writesAllowed) return true;
   if(!manager.journal.tradeHealthy) return false;
   if(!FileSeek(manager.journal.tradesHandle, 0, SEEK_END))
     {
      manager.journal.tradeHealthy = false;
      state.tradeJournalHealthy = false;
      state.analyticsReady = false;
      state.journalWriteFailures++;
      logger.Warning("Analytics trade journal seek failed; error=" +
                     IntegerToString(GetLastError()));
      return false;
     }
   ResetLastError();
   const string exit_reason = (trade.exitReasonMixed ? "MIXED_LATEST_" : "") +
      GGDealExitReasonText(trade.lastExitReason);
   const uint written = FileWrite(manager.journal.tradesHandle,
      "1", manager.journal.id, (string)trade.id,
      GGJournalSafeText(trade.symbol), GGPositionTypeText(trade.type),
      GGJournalTime(trade.openTime), GGJournalTime(trade.closeTime),
      GGJournalNumber(trade.entryVolume), GGJournalNumber(trade.exitVolume),
      GGJournalNumber(trade.averageEntry), GGJournalNumber(trade.averageExit),
      GGJournalNumber(trade.initialSL), GGJournalNumber(trade.initialTP),
      trade.rAvailable ? GGJournalNumber(trade.initialRiskMoney, 2) : "",
      GGJournalNumber(trade.grossProfit, 2),
      GGJournalNumber(trade.commission, 2), GGJournalNumber(trade.swap, 2),
      GGJournalNumber(trade.fee, 2), GGJournalNumber(trade.netResult, 2),
      trade.resultClass, exit_reason,
      trade.rAvailable ? GGJournalNumber(trade.rMultiple, 6) : "",
      trade.rAvailable ? "YES" : "NO", "YES");
   if(written == 0)
     {
      manager.journal.tradeHealthy = false;
      state.tradeJournalHealthy = false;
      state.analyticsReady = false;
      state.journalWriteFailures++;
      logger.Warning("Analytics trade journal write failed; error=" +
                     IntegerToString(GetLastError()));
      return false;
     }
   state.tradeRowsWritten++;
   FileFlush(manager.journal.tradesHandle);
   return true;
  }

void GGAnalyticsProcessPending(GGAnalyticsManager &manager,
                               const ulong magic,
                               GoldGuardRuntimeState &state,
                               GoldGuardLogger &logger,
                               const bool force=false)
  {
   if(!manager.config.enabled || ArraySize(manager.pendingIds) == 0) return;
   const datetime now = TimeCurrent();
   if(!force && manager.lastPendingAttempt > 0 &&
      now - manager.lastPendingAttempt < 10) return;
   manager.lastPendingAttempt = now;
   bool has_closed_candidate = false;
   for(int i = 0; i < ArraySize(manager.pendingIds); i++)
     {
      bool still_open = false;
      for(int j = 0; j < PositionsTotal(); j++)
        {
         const ulong ticket = PositionGetTicket(j);
         if(ticket != 0 && PositionSelectByTicket(ticket) &&
            (ulong)PositionGetInteger(POSITION_IDENTIFIER) ==
               manager.pendingIds[i])
            { still_open = true; break; }
        }
      if(!still_open) { has_closed_candidate = true; break; }
     }
   if(!has_closed_candidate) return;
   GGTradeLifecycle completed[];
   if(!GGCollectCompletedTrades(magic, manager.config.historyDays,
                                completed, logger))
     {
      state.analyticsRefreshFailures++;
      state.metricsHealthy = false;
      state.analyticsReady = false;
      return;
     }
   bool any_finalized = false;
   for(int i = ArraySize(manager.pendingIds) - 1; i >= 0; i--)
     {
      const ulong id = manager.pendingIds[i];
      if(GGAnalyticsHasId(manager.finalizedIds, id))
        {
         manager.pendingIds[i] = manager.pendingIds[ArraySize(manager.pendingIds)-1];
         ArrayResize(manager.pendingIds, ArraySize(manager.pendingIds)-1);
         continue;
        }
      int found = -1;
      for(int j = 0; j < ArraySize(completed); j++)
         if(completed[j].id == id) { found = j; break; }
      if(found < 0) continue; // open, incomplete, or outside selected range
      const int size = ArraySize(manager.finalizedIds);
      if(ArrayResize(manager.finalizedIds, size + 1) != size + 1)
        {
         state.analyticsRefreshFailures++;
         state.analyticsReady = false;
         logger.Warning("Analytics finalized-id allocation failed; trade row deferred");
         continue;
        }
      manager.finalizedIds[size] = id;
      GGAnalyticsWriteTrade(manager, completed[found], state, logger);
      GGJournalRow row;
      ZeroMemory(row);
      row.eventType = GG_EVENT_POSITION_CLOSED;
      row.serverTime = completed[found].closeTime;
      row.symbol = completed[found].symbol;
      row.direction = GGPositionTypeText(completed[found].type);
      row.positionIdentifier = (string)id;
      row.netPnl = GGJournalNumber(completed[found].netResult, 2);
      row.rMultiple = completed[found].rAvailable ?
         GGJournalNumber(completed[found].rMultiple, 6) : "";
      row.note = "result_class=" + completed[found].resultClass +
         "|exit_reason=" + GGDealExitReasonText(completed[found].lastExitReason);
      GGAnalyticsEmit(manager, row, state, logger);
      manager.pendingIds[i] = manager.pendingIds[ArraySize(manager.pendingIds)-1];
      ArrayResize(manager.pendingIds, ArraySize(manager.pendingIds)-1);
      any_finalized = true;
     }
   if(any_finalized)
     {
      GGComputePerformance(completed, manager.metrics);
      state.analyticsRefreshes++;
      state.lastAnalyticsRefreshTime = now;
      state.metricsHealthy = true;
      state.analyticsReady = manager.configValid &&
         (!manager.journal.writesAllowed ||
          (manager.journal.eventHealthy && manager.journal.tradeHealthy));
      GGAnalyticsPrintSummary(manager.metrics, state, logger);
     }
  }

void GGAnalyticsObservePositions(GGAnalyticsManager &manager,
                                 const GGManagedPosition &before[],
                                 const GGManagedPosition &after[],
                                 GoldGuardRuntimeState &state,
                                 GoldGuardLogger &logger)
  {
   if(!manager.config.enabled) return;
   for(int i = 0; i < ArraySize(after); i++)
     {
      const int prior = GGFindManagedPosition(before, after[i].identifier);
      if(prior < 0)
        {
         GGAnalyticsRecordPosition(manager, after[i], GG_EVENT_POSITION_OPENED,
                                   state, logger);
         continue;
        }
      if(!before[prior].initialStateRecovered && after[i].initialStateRecovered)
         GGAnalyticsRecordPosition(manager, after[i], GG_EVENT_POSITION_RECOVERED,
                                   state, logger);
      if(after[i].lastCheckedSL > 0.0 &&
         after[i].lastCheckedSL != before[prior].lastCheckedSL)
         GGAnalyticsRecordStop(manager, before[prior], after[i],
            after[i].lastConfirmedSL == after[i].lastCheckedSL ?
            "MODIFIED" : "CHECK_PASSED", state, logger);
      else if(after[i].currentSL != before[prior].currentSL)
         GGAnalyticsRecordStop(manager, before[prior], after[i],
            "AUTHORITATIVE_CHANGE", state, logger);
     }
   for(int i = 0; i < ArraySize(before); i++)
      if(GGFindManagedPosition(after, before[i].identifier) < 0)
         GGAnalyticsQueuePosition(manager, before[i].identifier);
  }

void GGAnalyticsShutdown(GGAnalyticsManager &manager,
                         const string symbol, const ulong magic,
                         const ENUM_GG_EXECUTION_MODE mode,
                         GoldGuardRuntimeState &state,
                         GoldGuardLogger &logger)
  {
   if(manager.config.enabled && manager.configValid)
     {
      GGAnalyticsProcessPending(manager, magic, state, logger, true);
      GGAnalyticsRefresh(manager, magic, state, logger);
      GGJournalRow row;
      ZeroMemory(row);
      row.eventType = GG_EVENT_SESSION_STOP;
      row.symbol = symbol;
      row.executionMode = GGExecutionModeText(mode);
      GGAnalyticsEmit(manager, row, state, logger);
      GGAnalyticsPrintSummary(manager.metrics, state, logger);
      GGAnalyticsPrintFunnel(state, logger);
     }
   GGAnalyticsDrainEvents(manager, state, logger);
   GGJournalClose(manager.journal);
  }

#endif
