#ifndef GOLDGUARD_RUNTIME_STATE_MQH
#define GOLDGUARD_RUNTIME_STATE_MQH

struct GoldGuardRuntimeState
  {
   bool     initialized;
   ulong    ticks_received;
   datetime start_time;
   bool     environmentChecked;
   bool     environmentReady;
  };

void GoldGuardResetRuntimeState(GoldGuardRuntimeState &state)
  {
   state.initialized = false;
   state.ticks_received = 0;
   state.start_time = 0;
   state.environmentChecked = false;
   state.environmentReady = false;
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
