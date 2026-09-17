#property version     "0.1"
#property description "GoldGuard Phase 0 EA skeleton. Trading is not implemented."

#include "Core/Config.mqh"
#include "Core/Types.mqh"
#include "Core/Logger.mqh"
#include "Core/RuntimeState.mqh"

// Reserved metadata for future phases; it is not used to access or manage trades.
input ulong InpMagicNumber = 20260917;
input bool  InpEnableDebugLogs = false;

GoldGuardLogger       g_logger;
GoldGuardRuntimeState g_runtime;

int OnInit()
  {
   g_logger.Initialize(InpEnableDebugLogs);
   GoldGuardInitializeRuntimeState(g_runtime);

   g_logger.Info(GOLDGUARD_EA_NAME + " " + GOLDGUARD_SEMANTIC_VERSION + " initializing");
   g_logger.Info("Symbol: " + _Symbol);
   g_logger.Info("Chart timeframe: " + EnumToString(_Period));
   g_logger.Info("Magic Number (metadata only): " + (string)InpMagicNumber);
   g_logger.Info("Phase 0 bootstrap active; trading functionality is not implemented");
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
   GoldGuardResetRuntimeState(g_runtime);
  }
