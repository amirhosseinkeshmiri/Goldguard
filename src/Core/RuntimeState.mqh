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
