#property description "GoldGuard Phase 8 research analytics with demo-only trading. Real-account trading is unavailable."

#include "Core/Config.mqh"
#include "Core/Types.mqh"
#include "Core/Logger.mqh"
#include "Core/RuntimeState.mqh"
#include "Core/BrokerEnvironment.mqh"
#include "Market/MarketData.mqh"
#include "Market/BarManager.mqh"
#include "Risk/RiskHistory.mqh"
#include "Risk/RiskGuards.mqh"
#include "Risk/PositionSizer.mqh"
#include "Risk/RiskManager.mqh"
#include "Filters/SpreadFilter.mqh"
#include "Filters/SessionFilter.mqh"
#include "Filters/VolatilityFilter.mqh"
#include "Filters/FilterManager.mqh"
#include "Strategy/StrategyMath.mqh"
#include "Strategy/TrendDetector.mqh"
#include "Strategy/PullbackDetector.mqh"
#include "Strategy/StopPlanner.mqh"
#include "Strategy/SignalEngine.mqh"
#include "Execution/ExecutionValidator.mqh"
#include "Execution/ExecutionTracker.mqh"
#include "Execution/PositionState.mqh"
#include "Execution/TradeExecutor.mqh"
#include "Execution/PositionRecovery.mqh"
#include "Execution/PositionManager.mqh"
#include "Analytics/Journal.mqh"
#include "Analytics/Metrics.mqh"
#include "Analytics/AnalyticsManager.mqh"

// Magic identifies GoldGuard-owned history, requests, and transactions.
input ulong InpMagicNumber = 20260917;
input bool  InpEnableDebugLogs = false;
input bool  InpRequireDemoAccount = true;
input int   InpHistoryBars = 500;
input double InpRiskPerTradePercent = 0.25;
input double InpMaxDailyLossPercent = 1.00;
input double InpMaxWeeklyLossPercent = 2.50;
input double InpMaxDrawdownPercent = 5.00;
input int InpMaxConsecutiveLosses = 2;
input int InpMaxTradesPerDay = 3;
input int InpMaxOpenPositions = 1;
input bool   InpSpreadFilterEnabled = true;
input int    InpSpreadLookbackBars = 50;
input int    InpMinSpreadSamples = 20;
input double InpMaxSpreadMedianMultiplier = 2.0;
input double InpMaxSpreadPoints = 0.0;
input bool   InpSessionFilterEnabled = true;
input bool   InpVolatilityFilterEnabled = true;
input int    InpVolatilityLookbackBars = 50;
input int    InpMinVolatilitySamples = 20;
input double InpMaxTrueRangeMedianMultiplier = 3.0;
input bool   InpStrategyEnabled = true;
input int    InpH1FastEmaPeriod = 50;
input int    InpH1SlowEmaPeriod = 200;
input int    InpH1AtrPeriod = 14;
input double InpMinTrendSeparationATR = 0.10;
input int    InpM15PullbackEmaPeriod = 20;
input int    InpM15AtrPeriod = 14;
input double InpMaxPullbackDepthATR = 0.75;
input double InpMinConfirmationBodyRatio = 0.35;
input int    InpSwingLookbackBars = 5;
input double InpStopBufferATR = 0.25;
input double InpInitialRiskReward = 2.0;
input ENUM_GG_EXECUTION_MODE InpExecutionMode = GG_EXECUTION_CHECK_ONLY;
input int InpMaxSignalAgeSeconds = 60;
input int InpMaxDeviationPoints = 20;
input bool InpBreakEvenEnabled = false;
input double InpBreakEvenTriggerR = 1.00;
input double InpBreakEvenOffsetR = 0.00;
input bool InpTrailingStopEnabled = false;
input double InpTrailingStartR = 1.50;
input int InpTrailingSwingLookbackBars = 3;
input double InpTrailingBufferATR = 0.25;
input int InpPositionMonitorSeconds = 2;
input bool InpAnalyticsEnabled = true;
input ENUM_GG_JOURNAL_MODE InpJournalMode = GG_JOURNAL_SIGNALS_AND_TRADES;
input int InpJournalFlushSeconds = 10;
input bool InpJournalInStrategyTester = true;
input bool InpJournalInOptimization = false;
input int InpAnalyticsHistoryDays = 0;

GoldGuardLogger       g_logger;
GoldGuardRuntimeState g_runtime;
GGSymbolSnapshot      g_symbol;
GGAccountSnapshot     g_account;
GGPermissionSnapshot  g_permissions;
GGTimeframeState      g_m15;
GGTimeframeState      g_h1;
GGRiskConfig          g_riskConfig;
GGRiskHistorySnapshot g_riskHistory;
GGRiskSnapshot        g_riskSnapshot;
GGFilterConfig         g_filterConfig;
GGFilterCache          g_filterCache;
GGStrategyConfig       g_strategyConfig;
GGExecutionConfig      g_executionConfig;
GGPositionManagerConfig g_positionConfig;
GGManagedPosition       g_managedPositions[];
GGAnalyticsManager       g_analytics;

void GGProcessApprovedExecution(const GGStrategySignal &signal,
                                GGExecutionResult &result)
  {
   g_runtime.executionCandidates++;
   ZeroMemory(result);
   if(g_executionConfig.mode == GG_EXECUTION_DISABLED)
     {
      result.reason = GG_EXECUTION_DISABLED_REASON;
      g_logger.Info("Signal approved but execution disabled; no OrderCheck or OrderSend");
      return;
     }
   if(!g_runtime.executionConfigValid || !g_runtime.executionEngineReady)
     {
      result.reason = GG_EXECUTION_REJECT_INVALID_CONFIG;
      GGLogExecutionRejected(signal, "Validator", result, "execution engine not ready", g_logger);
      return;
     }
   if(GGExecutionIdentityUsed(g_runtime, _Symbol, InpMagicNumber,
                              signal.signalBarTime, signal.direction))
     {
      result.reason = GG_EXECUTION_REJECT_DUPLICATE_SIGNAL;
      g_runtime.executionDuplicateRejected++;
      GGLogExecutionRejected(signal, "Validator", result, "attempt already recorded", g_logger);
      return;
     }
   if(!GGSignalAgeValid(signal.generatedAtServer, TimeCurrent(),
                        g_executionConfig.maxSignalAgeSeconds))
     {
      result.reason = GG_EXECUTION_REJECT_STALE_SIGNAL;
      g_runtime.executionStaleRejected++;
      GGLogExecutionRejected(signal, "Validator", result, "signal age exceeded", g_logger);
      return;
     }
   if(g_executionConfig.mode == GG_EXECUTION_DEMO_LIVE &&
      AccountInfoInteger(ACCOUNT_TRADE_MODE) != ACCOUNT_TRADE_MODE_DEMO)
     {
      result.reason = GG_EXECUTION_REJECT_NOT_DEMO;
      GGLogExecutionRejected(signal, "Validator", result, "demo account required", g_logger);
      return;
     }
   MqlTick fresh_tick;
   int tick_error = 0;
   if(!GGGetCurrentTick(_Symbol, fresh_tick, tick_error) ||
      !GGExecutionTickValid(fresh_tick, TimeCurrent(),
                            g_executionConfig.maxSignalAgeSeconds))
     {
      result.reason = GG_EXECUTION_REJECT_INVALID_TICK;
      GGLogExecutionRejected(signal, "Fresh Tick", result,
                             "SymbolInfoTick error=" + IntegerToString(tick_error), g_logger);
      return;
     }
   GGFilterDecision fresh_filter;
   const bool fresh_filter_passed =
      GGEvaluateCurrentConditions(_Symbol, g_filterConfig, g_filterCache,
                                  g_runtime, fresh_filter);
   GGAnalyticsRecordFilter(g_analytics, signal, fresh_filter, _Symbol,
                           "FINAL", g_runtime, g_logger);
   if(!fresh_filter_passed)
     {
      result.reason = GG_EXECUTION_REJECT_FILTERS_CHANGED;
      GGLogExecutionRejected(signal, "Fresh Filter", result,
                             GGFilterReasonText(fresh_filter.reason), g_logger);
      return;
     }
   GGRiskCandidate fresh_candidate;
   fresh_candidate.symbol = _Symbol;
   fresh_candidate.orderType = signal.direction == GG_SIGNAL_LONG ?
                               ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   fresh_candidate.entryPrice = signal.direction == GG_SIGNAL_LONG ?
                                fresh_tick.ask : fresh_tick.bid;
   fresh_candidate.stopLossPrice = signal.stopLossPrice;
   GGRiskDecision fresh_risk;
   const bool fresh_risk_approved =
      GGEvaluateRisk(fresh_candidate, g_riskConfig, InpMagicNumber,
                     g_runtime, g_riskHistory, g_riskSnapshot,
                     fresh_risk, g_logger);
   GGAnalyticsRecordRisk(g_analytics, signal, fresh_risk, _Symbol,
                         "FINAL", g_runtime, g_logger);
   if(!fresh_risk_approved)
     {
      result.reason = GG_EXECUTION_REJECT_RISK_CHANGED;
      GGLogExecutionRejected(signal, "Fresh Risk", result,
                             "EXECUTION_REJECTED_BY_FRESH_RISK: " +
                             GGRiskReasonText(fresh_risk.reason), g_logger);
      return;
     }
   if(GGAnyOwnedPositionMissingStop(InpMagicNumber))
     {
      result.reason = GG_EXECUTION_REJECT_UNPROTECTED_POSITION;
      GGLogExecutionRejected(signal, "Fresh Risk", result,
                             "owned position missing protective SL", g_logger);
      return;
     }
   double fresh_target = 0.0;
   if(!GGPlanResearchTarget(_Symbol, signal.direction,
                            fresh_candidate.entryPrice, signal.stopLossPrice,
                            signal.suggestedRiskReward, fresh_target))
     {
      result.reason = GG_EXECUTION_REJECT_INVALID_TARGET;
      GGLogExecutionRejected(signal, "Validator", result,
                             "fresh target calculation failed", g_logger);
      return;
     }
   MqlTick validation_tick;
   tick_error = 0;
   if(!GGGetCurrentTick(_Symbol, validation_tick, tick_error) ||
      !GGExecutionTickValid(validation_tick, TimeCurrent(),
                            g_executionConfig.maxSignalAgeSeconds) ||
      validation_tick.time_msc != fresh_tick.time_msc ||
      validation_tick.bid != fresh_tick.bid ||
      validation_tick.ask != fresh_tick.ask)
     {
      result.reason = GG_EXECUTION_REJECT_INVALID_TICK;
      GGLogExecutionRejected(signal, "Fresh Tick", result,
                             "price changed after final risk sizing; no retry", g_logger);
      return;
     }
   GGExecutionSymbolRules rules;
   ENUM_ORDER_TYPE_FILLING filling = ORDER_FILLING_FOK;
   result.referencePrice = fresh_candidate.entryPrice;
   result.requestedSL = signal.stopLossPrice;
   result.requestedTP = fresh_target;
   result.requestedVolume = fresh_risk.finalVolume;
   if(!GGValidateExecutionPlan(_Symbol, signal, g_executionConfig,
                               g_runtime, validation_tick, fresh_risk, fresh_target,
                               rules, filling, result, g_logger))
     {
      if(result.reason == GG_EXECUTION_REJECT_STALE_SIGNAL)
         g_runtime.executionStaleRejected++;
      GGLogExecutionRejected(signal, "Validator", result, "final plan failed", g_logger);
      return;
     }
   GGExecuteProtectedMarketRequest(_Symbol, InpMagicNumber, signal,
                                   g_executionConfig, rules, filling,
                                   validation_tick, fresh_risk, fresh_target,
                                   g_runtime, result, g_logger);
   if(result.reason != GG_EXECUTION_OK &&
      result.reason != GG_EXECUTION_ACCEPTED_UNCONFIRMED &&
      result.reason != GG_EXECUTION_REJECT_PARTIAL_FILL)
      GGLogExecutionRejected(signal,
                             result.orderSendCalled ? "Server" : "OrderCheck",
                             result, result.brokerComment, g_logger);
  }

void GGProcessStrategySignal(const GGStrategySignal &signal)
  {
   if(g_runtime.lastStrategySignalBarTime == signal.signalBarTime)
      return;
   g_runtime.lastStrategySignalBarTime = signal.signalBarTime;
   g_runtime.lastStrategySignalDirection = signal.direction;
   if(signal.direction == GG_SIGNAL_LONG) g_runtime.longSignals++;
   else if(signal.direction == GG_SIGNAL_SHORT) g_runtime.shortSignals++;
   g_logger.Info("Strategy signal: " + GGSignalText(signal.direction) +
                 "; closed M15 bar=" +
                 TimeToString(signal.signalBarTime, TIME_DATE | TIME_MINUTES) +
                 "; suggested stop=" + (string)signal.stopLossPrice);
   MqlTick tick;
   int error = 0;
   if(!GGGetCurrentTick(_Symbol, tick, error) ||
      !MathIsValidNumber(tick.bid) || !MathIsValidNumber(tick.ask) ||
      tick.bid <= 0.0 || tick.ask <= 0.0 || tick.ask < tick.bid)
     {
      g_logger.Warning("SIGNAL_INVALIDATED_BY_INVALID_TICK: current tick unavailable or invalid; error=" +
                       IntegerToString(error));
      GGAnalyticsRecordSignal(g_analytics, signal, _Symbol, 0.0, 0.0,
                              g_runtime, g_logger);
      return;
     }
   const double entry = signal.direction == GG_SIGNAL_LONG ? tick.ask : tick.bid;
   if((signal.direction == GG_SIGNAL_LONG && signal.stopLossPrice >= entry) ||
      (signal.direction == GG_SIGNAL_SHORT && signal.stopLossPrice <= entry))
     {
      g_logger.Warning("SIGNAL_INVALIDATED_BY_ENTRY_DRIFT: stop is on wrong side of current entry");
      GGAnalyticsRecordSignal(g_analytics, signal, _Symbol, entry, 0.0,
                              g_runtime, g_logger);
      return;
     }
   double target = 0.0;
   if(!GGPlanResearchTarget(_Symbol, signal.direction, entry,
                            signal.stopLossPrice, signal.suggestedRiskReward,
                            target))
     {
      g_logger.Warning("SIGNAL_PLAN_INVALID: research target unavailable");
      GGAnalyticsRecordSignal(g_analytics, signal, _Symbol, entry, 0.0,
                              g_runtime, g_logger);
      return;
     }
   GGAnalyticsRecordSignal(g_analytics, signal, _Symbol, entry, target,
                           g_runtime, g_logger);
   GGFilterDecision filter_decision;
   const bool filter_passed =
      GGEvaluateCurrentConditions(_Symbol, g_filterConfig, g_filterCache,
                                  g_runtime, filter_decision);
   GGAnalyticsRecordFilter(g_analytics, signal, filter_decision, _Symbol,
                           "INITIAL", g_runtime, g_logger);
   if(!filter_passed)
     {
      g_runtime.filterRejectedSignals++;
      g_logger.Warning("SIGNAL_REJECTED_BY_FILTERS: " +
                       GGFilterReasonText(filter_decision.reason) +
                       "; direction=" + GGSignalText(signal.direction) +
                       "; signal bar=" +
                       TimeToString(signal.signalBarTime, TIME_DATE | TIME_MINUTES));
      return;
     }
   GGRiskCandidate candidate;
   candidate.symbol = _Symbol;
   candidate.orderType = signal.direction == GG_SIGNAL_LONG ?
                         ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   candidate.entryPrice = entry;
   candidate.stopLossPrice = signal.stopLossPrice;
   GGRiskDecision risk_decision;
   const bool risk_approved =
      GGEvaluateRisk(candidate, g_riskConfig, InpMagicNumber,
                     g_runtime, g_riskHistory, g_riskSnapshot,
                     risk_decision, g_logger);
   GGAnalyticsRecordRisk(g_analytics, signal, risk_decision, _Symbol,
                         "INITIAL", g_runtime, g_logger);
   if(!risk_approved)
     {
      g_runtime.riskRejectedSignals++;
      g_logger.Warning("SIGNAL_REJECTED_BY_RISK: " +
                       GGRiskReasonText(risk_decision.reason) +
                       "; direction=" + GGSignalText(signal.direction) +
                       "; signal bar=" +
                       TimeToString(signal.signalBarTime, TIME_DATE | TIME_MINUTES));
      return;
     }
   g_runtime.riskApprovedSignals++;
   g_logger.Info("===== GOLDGUARD APPROVED SIGNAL =====");
   g_logger.Info("Direction: " + GGSignalText(signal.direction) +
                 "; Signal Bar: " +
                 TimeToString(signal.signalBarTime, TIME_DATE | TIME_MINUTES));
   g_logger.Info("Entry Reference: " + (string)entry +
                 "; Stop: " + (string)signal.stopLossPrice +
                 "; Suggested Target: " + (string)target);
   g_logger.Info("Filter Result: PASS; Risk Result: APPROVED");
   g_logger.Info("Final Volume: " + (string)risk_decision.finalVolume +
                 "; Estimated Loss: " + (string)risk_decision.estimatedLossMoney +
                 "; Estimated Risk %: " + (string)risk_decision.estimatedRiskPercent);
   GGExecutionResult execution_result;
   GGProcessApprovedExecution(signal, execution_result);
   GGAnalyticsRecordExecution(g_analytics, signal, execution_result,
                              _Symbol, g_executionConfig.mode,
                              g_runtime, g_logger);
  }

int OnInit()
  {
   g_logger.Initialize(InpEnableDebugLogs);
   GoldGuardInitializeRuntimeState(g_runtime);

   g_logger.Info(GOLDGUARD_EA_NAME + " " + GOLDGUARD_SEMANTIC_VERSION + " initializing");
   g_logger.Info("Symbol: " + _Symbol);
   g_logger.Info("Chart timeframe: " + EnumToString(_Period));
   g_logger.Info("Risk history Magic Number: " + (string)InpMagicNumber);
   g_runtime.environmentReady = GGInspectBrokerEnvironment(_Symbol, InpRequireDemoAccount,
                                                           g_symbol, g_account, g_permissions,
                                                           g_logger);
   g_runtime.environmentChecked = true;
   if(InpHistoryBars < GG_MIN_HISTORY_BARS || InpHistoryBars > GG_MAX_HISTORY_BARS)
     {
      g_logger.Error("InpHistoryBars must be between " +
                     IntegerToString(GG_MIN_HISTORY_BARS) + " and " +
                     IntegerToString(GG_MAX_HISTORY_BARS) +
                     "; received " + IntegerToString(InpHistoryBars));
      return INIT_PARAMETERS_INCORRECT;
     }
   GGInitializeBarManager(g_m15, g_h1);
   GGUpdateBarManager(_Symbol, InpHistoryBars, g_m15, g_h1, g_logger);
   g_runtime.marketDataChecked = true;
   g_runtime.m15Ready = g_m15.historyReady && g_m15.primed;
   g_runtime.h1Ready = g_h1.historyReady && g_h1.primed;
   g_runtime.marketDataReady = g_runtime.m15Ready && g_runtime.h1Ready;
   GGLogBarManagerReport(_Symbol, InpHistoryBars, g_m15, g_h1, g_logger);
   GGLogCurrentTick(_Symbol, g_logger);
   g_riskConfig.riskPercent = InpRiskPerTradePercent;
   g_riskConfig.dailyLossPercent = InpMaxDailyLossPercent;
   g_riskConfig.weeklyLossPercent = InpMaxWeeklyLossPercent;
   g_riskConfig.drawdownPercent = InpMaxDrawdownPercent;
   g_riskConfig.maxConsecutiveLosses = InpMaxConsecutiveLosses;
   g_riskConfig.maxTradesPerDay = InpMaxTradesPerDay;
   g_riskConfig.maxOpenPositions = InpMaxOpenPositions;
   GGInitializeRiskManager(g_riskConfig, InpMagicNumber, g_runtime,
                           g_riskHistory, g_riskSnapshot, g_logger);
   GGMaybeRunRiskDiagnostic(InpEnableDebugLogs, _Symbol, g_riskConfig,
                            InpMagicNumber, g_runtime, g_riskHistory,
                            g_riskSnapshot, g_logger);
   g_filterConfig.spreadEnabled = InpSpreadFilterEnabled;
   g_filterConfig.spreadLookbackBars = InpSpreadLookbackBars;
   g_filterConfig.minSpreadSamples = InpMinSpreadSamples;
   g_filterConfig.maxSpreadMedianMultiplier = InpMaxSpreadMedianMultiplier;
   g_filterConfig.maxSpreadPoints = InpMaxSpreadPoints;
   g_filterConfig.sessionEnabled = InpSessionFilterEnabled;
   g_filterConfig.volatilityEnabled = InpVolatilityFilterEnabled;
   g_filterConfig.volatilityLookbackBars = InpVolatilityLookbackBars;
   g_filterConfig.minVolatilitySamples = InpMinVolatilitySamples;
   g_filterConfig.maxTrueRangeMedianMultiplier = InpMaxTrueRangeMedianMultiplier;
   GGInitializeFilterManager(_Symbol, g_filterConfig, g_m15,
                             g_runtime, g_filterCache, g_logger);
   GGMaybeRunFilterDiagnostic(InpEnableDebugLogs, _Symbol, g_filterConfig,
                              g_runtime, g_filterCache, g_logger);
   g_strategyConfig.enabled = InpStrategyEnabled;
   g_strategyConfig.h1FastEmaPeriod = InpH1FastEmaPeriod;
   g_strategyConfig.h1SlowEmaPeriod = InpH1SlowEmaPeriod;
   g_strategyConfig.h1AtrPeriod = InpH1AtrPeriod;
   g_strategyConfig.minTrendSeparationATR = InpMinTrendSeparationATR;
   g_strategyConfig.m15PullbackEmaPeriod = InpM15PullbackEmaPeriod;
   g_strategyConfig.m15AtrPeriod = InpM15AtrPeriod;
   g_strategyConfig.maxPullbackDepthATR = InpMaxPullbackDepthATR;
   g_strategyConfig.minConfirmationBodyRatio = InpMinConfirmationBodyRatio;
   g_strategyConfig.swingLookbackBars = InpSwingLookbackBars;
   g_strategyConfig.stopBufferATR = InpStopBufferATR;
   g_strategyConfig.initialRiskReward = InpInitialRiskReward;
   GGRefreshStrategyReadiness(g_strategyConfig, InpHistoryBars, g_runtime);
   if(InpStrategyEnabled && !g_runtime.strategyConfigValid)
      g_logger.Error("Strategy configuration invalid; engine fails closed");
   if(InpStrategyEnabled && !g_runtime.strategySelfCheckPassed)
      g_logger.Error("Strategy synthetic self-check failed; engine fails closed");
   GGLogStrategyConfig(g_strategyConfig, InpHistoryBars, g_runtime, g_logger);
   GGMaybeStrategySnapshot(InpEnableDebugLogs, _Symbol, InpHistoryBars,
                           g_strategyConfig, g_m15, g_h1,
                           g_runtime, g_logger);
   g_executionConfig.mode = InpExecutionMode;
   g_executionConfig.maxSignalAgeSeconds = InpMaxSignalAgeSeconds;
   g_executionConfig.maxDeviationPoints = InpMaxDeviationPoints;
   GGRefreshExecutionReadiness(_Symbol, g_executionConfig, g_runtime, g_logger);
   g_logger.Info("===== GoldGuard Execution Engine =====");
   g_logger.Info("Version: " + GOLDGUARD_SEMANTIC_VERSION);
   g_logger.Info("Execution Mode: " + GGExecutionModeText(g_executionConfig.mode));
   g_logger.Info("REAL ACCOUNT EXECUTION: NOT AVAILABLE IN PHASE 7");
   g_logger.Info("Demo Live Execution: " +
                 (g_executionConfig.mode == GG_EXECUTION_DEMO_LIVE &&
                  AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_DEMO ?
                  "YES" : "NO"));
   g_logger.Info("Execution Engine Ready: " +
                 (g_runtime.executionEngineReady ? "YES" : "NO"));
   g_positionConfig.breakEvenEnabled = InpBreakEvenEnabled;
   g_positionConfig.breakEvenTriggerR = InpBreakEvenTriggerR;
   g_positionConfig.breakEvenOffsetR = InpBreakEvenOffsetR;
   g_positionConfig.trailingEnabled = InpTrailingStopEnabled;
   g_positionConfig.trailingStartR = InpTrailingStartR;
   g_positionConfig.trailingSwingLookbackBars = InpTrailingSwingLookbackBars;
   g_positionConfig.trailingBufferATR = InpTrailingBufferATR;
   g_positionConfig.monitorSeconds = InpPositionMonitorSeconds;
   g_runtime.positionManagerChecked = true;
   g_runtime.positionManagerReady =
      GGValidPositionManagerConfig(g_positionConfig) &&
      g_executionConfig.mode >= GG_EXECUTION_DISABLED &&
      g_executionConfig.mode <= GG_EXECUTION_DEMO_LIVE &&
      GGPositionMathSelfCheck() &&
      (!g_positionConfig.trailingEnabled ||
       g_strategyConfig.m15AtrPeriod >= 2);
   GGScanManagedPositions(g_managedPositions, g_positionConfig,
                          InpMagicNumber, g_runtime, g_logger);
   g_logger.Info("===== GoldGuard Position Manager =====");
   g_logger.Info("Break-Even: " + (g_positionConfig.breakEvenEnabled ? "ENABLED" : "DISABLED") +
                 "; Trigger: " + (string)g_positionConfig.breakEvenTriggerR +
                 "R; Offset: " + (string)g_positionConfig.breakEvenOffsetR + "R");
   g_logger.Info("Trailing Stop: " + (g_positionConfig.trailingEnabled ? "ENABLED" : "DISABLED") +
                 "; Start: " + (string)g_positionConfig.trailingStartR +
                 "R; Swing Lookback: " + (string)g_positionConfig.trailingSwingLookbackBars +
                 "; Buffer: " + (string)g_positionConfig.trailingBufferATR + " ATR");
   g_logger.Info("Monitor Interval: " + IntegerToString(g_positionConfig.monitorSeconds) +
                 " seconds; Modification Mode: " + GGExecutionModeText(g_executionConfig.mode));
   g_logger.Info("Real Account Modifications: NOT AVAILABLE");
   g_logger.Info("Position Manager Ready: " +
                 (g_runtime.positionManagerReady ? "YES" : "NO") +
                 "; Managed Positions: " + IntegerToString(ArraySize(g_managedPositions)));
   if(!EventSetTimer(g_runtime.positionManagerReady ?
                     g_positionConfig.monitorSeconds : 2))
      g_logger.Warning("Position Manager timer unavailable; periodic monitoring disabled");
   GGAnalyticsConfig analytics_config;
   analytics_config.enabled = InpAnalyticsEnabled;
   analytics_config.journalMode = InpJournalMode;
   analytics_config.flushSeconds = InpJournalFlushSeconds;
   analytics_config.journalInTester = InpJournalInStrategyTester;
   analytics_config.journalInOptimization = InpJournalInOptimization;
   analytics_config.historyDays = InpAnalyticsHistoryDays;
   GGAnalyticsInitialize(g_analytics, analytics_config, _Symbol,
                         InpMagicNumber, g_executionConfig.mode,
                         g_runtime, g_logger);
   for(int i = 0; i < ArraySize(g_managedPositions); i++)
      GGAnalyticsRecordPosition(g_analytics, g_managedPositions[i],
                                GG_EVENT_POSITION_RECOVERED,
                                g_runtime, g_logger);
   g_logger.Info("Initialization successful");
   return INIT_SUCCEEDED;
  }

void OnTimer()
  {
   if(!g_runtime.initialized) return;
   GGManagedPosition before[];
   ArrayResize(before, ArraySize(g_managedPositions));
   for(int i = 0; i < ArraySize(g_managedPositions); i++)
      before[i] = g_managedPositions[i];
   GGMonitorManagedPositions(g_managedPositions, g_positionConfig,
                             g_executionConfig.mode, InpMagicNumber,
                             g_strategyConfig.m15AtrPeriod, g_runtime,
                             g_logger);
   GGAnalyticsObservePositions(g_analytics, before, g_managedPositions,
                               g_runtime, g_logger);
   GGAnalyticsProcessPending(g_analytics, InpMagicNumber,
                             g_runtime, g_logger);
   GGAnalyticsDrainEvents(g_analytics, g_runtime, g_logger);
   GGJournalPeriodicFlush(g_analytics.journal, InpJournalFlushSeconds);
  }

void OnTick()
  {
   if(!g_runtime.initialized)
      return;
   GoldGuardRecordTick(g_runtime);
   const ulong previous_m15_events = g_m15.newBarEvents;
   const bool was_ready = g_runtime.marketDataReady;
   GGUpdateBarManager(_Symbol, InpHistoryBars, g_m15, g_h1, g_logger);
   g_runtime.m15Ready = g_m15.historyReady && g_m15.primed;
   g_runtime.h1Ready = g_h1.historyReady && g_h1.primed;
   g_runtime.marketDataReady = g_runtime.m15Ready && g_runtime.h1Ready;
   if(g_runtime.marketDataReady != was_ready)
      g_logger.Info("Market Data Ready: " + (g_runtime.marketDataReady ? "YES" : "NO"));
   const bool risk_was_ready = g_runtime.riskEngineReady;
   GGMonitorRisk(g_riskConfig, InpMagicNumber, g_runtime,
                 g_riskHistory, g_riskSnapshot, false, g_logger);
   if(!risk_was_ready && g_runtime.riskEngineReady)
      GGLogRiskReport(g_riskConfig, g_runtime, g_riskSnapshot, g_logger);
   GGMaybeRunRiskDiagnostic(InpEnableDebugLogs, _Symbol, g_riskConfig,
                            InpMagicNumber, g_runtime, g_riskHistory,
                            g_riskSnapshot, g_logger);
   GGRefreshFilterBaselines(_Symbol, g_filterConfig, g_m15,
                            g_runtime, g_filterCache);
   GGMonitorFilters(_Symbol, g_filterConfig, g_runtime, g_filterCache, g_logger);
   GGMaybeRunFilterDiagnostic(InpEnableDebugLogs, _Symbol, g_filterConfig,
                              g_runtime, g_filterCache, g_logger);
   const bool strategy_was_ready = g_runtime.strategyEngineReady;
   GGRefreshStrategyReadiness(g_strategyConfig, InpHistoryBars, g_runtime);
   if(g_runtime.strategyEngineReady != strategy_was_ready)
      g_logger.Info("Strategy Engine Ready: " +
                    (g_runtime.strategyEngineReady ? "YES" : "NO"));
   GGMaybeStrategySnapshot(InpEnableDebugLogs, _Symbol, InpHistoryBars,
                           g_strategyConfig, g_m15, g_h1,
                           g_runtime, g_logger);
   const bool execution_was_ready = g_runtime.executionEngineReady;
   GGRefreshExecutionReadiness(_Symbol, g_executionConfig, g_runtime, g_logger);
   if(g_runtime.executionEngineReady != execution_was_ready)
      g_logger.Info("Execution Engine Ready: " +
                    (g_runtime.executionEngineReady ? "YES" : "NO"));
   if(g_strategyConfig.enabled && g_m15.newBarEvents > previous_m15_events &&
      g_m15.lastClosedBarTime > 0 &&
      g_runtime.lastStrategyEvaluatedM15BarTime != g_m15.lastClosedBarTime)
     {
      g_runtime.lastStrategyEvaluatedM15BarTime = g_m15.lastClosedBarTime;
      g_runtime.strategyEvaluations++;
      GGStrategyEvaluation evaluation;
      GGEvaluateClosedM15(_Symbol, InpHistoryBars, g_strategyConfig,
                          g_m15, g_h1, g_runtime, evaluation, g_logger);
      GGAnalyticsRecordEvaluation(g_analytics, evaluation,
                                  g_m15.lastClosedBarTime, _Symbol,
                                  g_runtime, g_logger);
      if(evaluation.signalFound)
        {
         evaluation.signal.generatedAtServer = TimeCurrent();
         GGProcessStrategySignal(evaluation.signal);
        }
      else
         g_logger.Debug("Strategy no signal on closed M15 " +
                        TimeToString(g_m15.lastClosedBarTime,
                                     TIME_DATE | TIME_MINUTES) +
                        "; reason=" + GGStrategyReasonText(evaluation.reason));
     }
  }

void OnTradeTransaction(const MqlTradeTransaction &trans,
                        const MqlTradeRequest &request,
                        const MqlTradeResult &result)
  {
   GGTrackTradeTransaction(trans, request, result, InpMagicNumber, g_logger);
   GGAnalyticsObserveTransaction(g_analytics, trans, InpMagicNumber,
                                 g_managedPositions, g_runtime, g_logger);
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   GGAnalyticsShutdown(g_analytics, _Symbol, InpMagicNumber,
                       g_executionConfig.mode, g_runtime, g_logger);
   g_logger.Info("Deinitialization reason code: " + IntegerToString(reason));
   g_logger.Info("Ticks received: " + (string)g_runtime.ticks_received);
   g_logger.Info("Last startup environment readiness: " +
                 (g_runtime.environmentReady ? "READY" : "NOT READY"));
   g_logger.Info("Market data ready at removal: " +
                 (g_runtime.marketDataReady ? "YES" : "NO"));
   g_logger.Info("M15 new-bar events: " + (string)g_m15.newBarEvents);
   g_logger.Info("H1 new-bar events: " + (string)g_h1.newBarEvents);
   g_logger.Info("Risk engine ready at removal: " +
                 (g_runtime.riskEngineReady ? "YES" : "NO"));
   g_logger.Info("Runtime drawdown guard latched: " +
                 (g_runtime.drawdownBreached ? "YES" : "NO"));
   g_logger.Info("Filter engine ready at removal: " +
                 (g_runtime.filterEngineReady ? "YES" : "NO"));
   g_logger.Info("Strategy engine ready at removal: " +
                 (g_runtime.strategyEngineReady ? "YES" : "NO"));
   g_logger.Info("Strategy evaluations/long/short signals: " +
                 (string)g_runtime.strategyEvaluations + "/" +
                 (string)g_runtime.longSignals + "/" +
                 (string)g_runtime.shortSignals);
   g_logger.Info("Filter-rejected/risk-rejected/risk-approved signals: " +
                 (string)g_runtime.filterRejectedSignals + "/" +
                 (string)g_runtime.riskRejectedSignals + "/" +
                 (string)g_runtime.riskApprovedSignals);
   g_logger.Info("Execution candidates/duplicate/stale rejections: " +
                 (string)g_runtime.executionCandidates + "/" +
                 (string)g_runtime.executionDuplicateRejected + "/" +
                 (string)g_runtime.executionStaleRejected);
   g_logger.Info("Order checks/passed/rejected: " +
                 (string)g_runtime.orderChecks + "/" +
                 (string)g_runtime.orderCheckPassed + "/" +
                 (string)g_runtime.orderCheckRejected);
   g_logger.Info("OrderSend attempts/executed/partial/server rejected: " +
                 (string)g_runtime.orderSendAttempts + "/" +
                 (string)g_runtime.ordersExecuted + "/" +
                 (string)g_runtime.partialFills + "/" +
                 (string)g_runtime.serverRejectedExecutions);
   g_logger.Info("Position Manager Ready at removal: " +
                 (g_runtime.positionManagerReady ? "YES" : "NO") +
                 "; Managed Positions: " + IntegerToString(ArraySize(g_managedPositions)));
   g_logger.Info("Positions discovered/recovered/closed observed: " +
                 (string)g_runtime.positionsDiscovered + "/" +
                 (string)g_runtime.positionsRecovered + "/" +
                 (string)g_runtime.positionsClosedObserved);
   g_logger.Info("Break-even candidates/applied; trailing candidates/applied: " +
                 (string)g_runtime.breakEvenCandidates + "/" +
                 (string)g_runtime.breakEvenApplied + "; " +
                 (string)g_runtime.trailingCandidates + "/" +
                 (string)g_runtime.trailingApplied);
   g_logger.Info("SLTP check-only passed/modify attempts/success/rejected: " +
                 (string)g_runtime.managementCheckOnlyPassed + "/" +
                 (string)g_runtime.positionModifyAttempts + "/" +
                 (string)g_runtime.positionModifySuccess + "/" +
                 (string)g_runtime.positionModifyRejected);
   g_logger.Info("Analytics events/write failures/trade rows/refreshes/refresh failures: " +
                 (string)g_runtime.journalEventsWritten + "/" +
                 (string)g_runtime.journalWriteFailures + "/" +
                 (string)g_runtime.tradeRowsWritten + "/" +
                 (string)g_runtime.analyticsRefreshes + "/" +
                 (string)g_runtime.analyticsRefreshFailures);
   GoldGuardResetRuntimeState(g_runtime);
  }
