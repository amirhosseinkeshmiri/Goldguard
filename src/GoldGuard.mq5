#property description "GoldGuard Phase 2 read-only market data engine. Trading is not implemented."

#include "Core/Config.mqh"
#include "Core/Types.mqh"
#include "Core/Logger.mqh"
#include "Core/RuntimeState.mqh"
#include "Core/BrokerEnvironment.mqh"
#include "Market/MarketData.mqh"
#include "Market/BarManager.mqh"

// Reserved metadata for future phases; it is not used to access or manage trades.
input ulong InpMagicNumber = 20260917;
input bool  InpEnableDebugLogs = false;
input bool  InpRequireDemoAccount = true;
input int   InpHistoryBars = 500;

GoldGuardLogger       g_logger;
GoldGuardRuntimeState g_runtime;
GGSymbolSnapshot      g_symbol;
GGAccountSnapshot     g_account;
GGPermissionSnapshot  g_permissions;
GGTimeframeState      g_m15;
GGTimeframeState      g_h1;

int OnInit()
  {
   g_logger.Initialize(InpEnableDebugLogs);
   GoldGuardInitializeRuntimeState(g_runtime);

   g_logger.Info(GOLDGUARD_EA_NAME + " " + GOLDGUARD_SEMANTIC_VERSION + " initializing");
   g_logger.Info("Symbol: " + _Symbol);
   g_logger.Info("Chart timeframe: " + EnumToString(_Period));
   g_logger.Info("Magic Number (metadata only): " + (string)InpMagicNumber);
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
   GoldGuardResetRuntimeState(g_runtime);
  }
