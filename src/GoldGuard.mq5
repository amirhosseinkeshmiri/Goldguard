#property description "GoldGuard Phase 4 read-only safety filters. Trading is not implemented."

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

// Magic identifies GoldGuard-owned history; it is never used to submit trades.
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
   g_logger.Info("Initialization successful");
   return INIT_SUCCEEDED;
  }

void OnTick()
  {
   if(!g_runtime.initialized)
      return;
   GoldGuardRecordTick(g_runtime);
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
  }

void OnDeinit(const int reason)
  {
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
   GoldGuardResetRuntimeState(g_runtime);
  }
