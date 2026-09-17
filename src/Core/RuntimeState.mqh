#ifndef GOLDGUARD_RUNTIME_STATE_MQH
#define GOLDGUARD_RUNTIME_STATE_MQH

struct GoldGuardRuntimeState
  {
   bool     initialized;
   ulong    ticks_received;
   datetime start_time;
   bool     environmentChecked;
   bool     environmentReady;
   bool     marketDataChecked;
   bool     marketDataReady;
   bool     m15Ready;
   bool     h1Ready;
   bool     riskEngineChecked;
   bool     riskEngineReady;
   bool     riskConfigValid;
   bool     riskDiagnosticPerformed;
   double   runtimePeakEquity;
   double   currentDrawdownPercent;
   bool     drawdownBreached;
   bool     dailyLossBreached;
   bool     weeklyLossBreached;
   datetime currentRiskDay;
   datetime currentRiskWeek;
   datetime lastRiskHistoryRefresh;
   datetime lastRiskWarningTime;
   bool     filterEngineChecked;
   bool     filterEngineReady;
   bool     filterConfigValid;
   bool     filterDiagnosticPerformed;
   bool     lastFilterPassed;
   ENUM_GG_FILTER_REJECT_REASON lastFilterReason;
   datetime lastFilterEvaluationTime;
   datetime lastFilterLogTime;
   datetime lastFilterBaselineAttemptTime;
   bool     strategyEngineChecked;
   bool     strategyEngineReady;
   bool     strategyConfigValid;
   bool     strategySelfCheckPassed;
   bool     strategySnapshotPerformed;
   datetime lastStrategyEvaluatedM15BarTime;
   datetime lastStrategySignalBarTime;
   ENUM_GG_SIGNAL_DIRECTION lastStrategySignalDirection;
   ulong    strategyEvaluations;
   ulong    longSignals;
   ulong    shortSignals;
   ulong    filterRejectedSignals;
   ulong    riskRejectedSignals;
   ulong    riskApprovedSignals;
   bool     executionEngineChecked;
   bool     executionEngineReady;
   bool     executionConfigValid;
   bool     executionAttempted;
   string   lastExecutionSymbol;
   ulong    lastExecutionMagic;
   datetime lastExecutionSignalBarTime;
   ENUM_GG_SIGNAL_DIRECTION lastExecutionDirection;
   ulong    executionCandidates;
   ulong    executionDuplicateRejected;
   ulong    executionStaleRejected;
   ulong    orderChecks;
   ulong    orderCheckPassed;
   ulong    orderCheckRejected;
   ulong    orderSendAttempts;
   ulong    ordersExecuted;
   ulong    partialFills;
   ulong    serverRejectedExecutions;
   bool     positionManagerChecked;
   bool     positionManagerReady;
   ulong    positionsDiscovered;
   ulong    positionsRecovered;
   ulong    breakEvenCandidates;
   ulong    breakEvenApplied;
   ulong    trailingCandidates;
   ulong    trailingApplied;
   ulong    managementCheckOnlyPassed;
   ulong    positionModifyAttempts;
   ulong    positionModifySuccess;
   ulong    positionModifyRejected;
   ulong    positionsClosedObserved;
   ulong    journalEventsWritten;
   ulong    journalWriteFailures;
   ulong    tradeRowsWritten;
   ulong    analyticsRefreshes;
   ulong    analyticsRefreshFailures;
   datetime lastAnalyticsRefreshTime;
   bool     analyticsReady;
   bool     eventJournalHealthy;
   bool     tradeJournalHealthy;
   bool     metricsHealthy;
  };

void GoldGuardResetRuntimeState(GoldGuardRuntimeState &state)
  {
   state.initialized = false;
   state.ticks_received = 0;
   state.start_time = 0;
   state.environmentChecked = false;
   state.environmentReady = false;
   state.marketDataChecked = false;
   state.marketDataReady = false;
   state.m15Ready = false;
   state.h1Ready = false;
   state.riskEngineChecked = false;
   state.riskEngineReady = false;
   state.riskConfigValid = false;
   state.riskDiagnosticPerformed = false;
   state.runtimePeakEquity = 0.0;
   state.currentDrawdownPercent = 0.0;
   state.drawdownBreached = false;
   state.dailyLossBreached = false;
   state.weeklyLossBreached = false;
   state.currentRiskDay = 0;
   state.currentRiskWeek = 0;
   state.lastRiskHistoryRefresh = 0;
   state.lastRiskWarningTime = 0;
   state.filterEngineChecked = false;
   state.filterEngineReady = false;
   state.filterConfigValid = false;
   state.filterDiagnosticPerformed = false;
   state.lastFilterPassed = false;
   state.lastFilterReason = GG_FILTER_REJECT_INVALID_CONFIG;
   state.lastFilterEvaluationTime = 0;
   state.lastFilterLogTime = 0;
   state.lastFilterBaselineAttemptTime = 0;
   state.strategyEngineChecked = false;
   state.strategyEngineReady = false;
   state.strategyConfigValid = false;
   state.strategySelfCheckPassed = false;
   state.strategySnapshotPerformed = false;
   state.lastStrategyEvaluatedM15BarTime = 0;
   state.lastStrategySignalBarTime = 0;
   state.lastStrategySignalDirection = GG_SIGNAL_NONE;
   state.strategyEvaluations = 0;
   state.longSignals = 0;
   state.shortSignals = 0;
   state.filterRejectedSignals = 0;
   state.riskRejectedSignals = 0;
   state.riskApprovedSignals = 0;
   state.executionEngineChecked = false;
   state.executionEngineReady = false;
   state.executionConfigValid = false;
   state.executionAttempted = false;
   state.lastExecutionSymbol = "";
   state.lastExecutionMagic = 0;
   state.lastExecutionSignalBarTime = 0;
   state.lastExecutionDirection = GG_SIGNAL_NONE;
   state.executionCandidates = 0;
   state.executionDuplicateRejected = 0;
   state.executionStaleRejected = 0;
   state.orderChecks = 0;
   state.orderCheckPassed = 0;
   state.orderCheckRejected = 0;
   state.orderSendAttempts = 0;
   state.ordersExecuted = 0;
   state.partialFills = 0;
   state.serverRejectedExecutions = 0;
   state.positionManagerChecked = false;
   state.positionManagerReady = false;
   state.positionsDiscovered = 0;
   state.positionsRecovered = 0;
   state.breakEvenCandidates = 0;
   state.breakEvenApplied = 0;
   state.trailingCandidates = 0;
   state.trailingApplied = 0;
   state.managementCheckOnlyPassed = 0;
   state.positionModifyAttempts = 0;
   state.positionModifySuccess = 0;
   state.positionModifyRejected = 0;
   state.positionsClosedObserved = 0;
   state.journalEventsWritten = 0;
   state.journalWriteFailures = 0;
   state.tradeRowsWritten = 0;
   state.analyticsRefreshes = 0;
   state.analyticsRefreshFailures = 0;
   state.lastAnalyticsRefreshTime = 0;
   state.analyticsReady = false;
   state.eventJournalHealthy = false;
   state.tradeJournalHealthy = false;
   state.metricsHealthy = false;
  }

void GoldGuardInitializeRuntimeState(GoldGuardRuntimeState &state)
  {
   GoldGuardResetRuntimeState(state);
   state.start_time = TimeLocal();
   state.initialized = true;
  }

void GoldGuardRecordTick(GoldGuardRuntimeState &state)
  {
   state.ticks_received++;
  }

#endif
