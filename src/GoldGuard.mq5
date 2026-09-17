#property description "GoldGuard Phase 1 read-only environment diagnostics. Trading is not implemented."

#include "Core/Config.mqh"
#include "Core/Types.mqh"
#include "Core/Logger.mqh"
#include "Core/RuntimeState.mqh"
#include "Core/BrokerEnvironment.mqh"

// Reserved metadata for future phases; it is not used to access or manage trades.
input ulong InpMagicNumber = 20260917;
input bool  InpEnableDebugLogs = false;
input bool  InpRequireDemoAccount = true;

GoldGuardLogger       g_logger;
GoldGuardRuntimeState g_runtime;
GGSymbolSnapshot      g_symbol;
GGAccountSnapshot     g_account;
GGPermissionSnapshot  g_permissions;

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
   g_logger.Info("Initialization successful");
   return INIT_SUCCEEDED;
  }

void OnTick()
  {
   if(g_runtime.initialized)
      GoldGuardRecordTick(g_runtime);
  }

void OnDeinit(const int reason)
  {
   g_logger.Info("Deinitialization reason code: " + IntegerToString(reason));
   g_logger.Info("Ticks received: " + (string)g_runtime.ticks_received);
   g_logger.Info("Last startup environment readiness: " +
                 (g_runtime.environmentReady ? "READY" : "NOT READY"));
   GoldGuardResetRuntimeState(g_runtime);
  }
