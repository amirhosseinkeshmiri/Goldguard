#ifndef GOLDGUARD_STOP_PLANNER_MQH
#define GOLDGUARD_STOP_PLANNER_MQH

double GGOutwardPrice(const double raw, const double tick_size,
                      const ENUM_GG_SIGNAL_DIRECTION direction)
  {
   double aligned = direction == GG_SIGNAL_LONG ?
      MathFloor(raw / tick_size) * tick_size :
      MathCeil(raw / tick_size) * tick_size;
   if(direction == GG_SIGNAL_LONG && aligned > raw) aligned -= tick_size;
   if(direction == GG_SIGNAL_SHORT && aligned < raw) aligned += tick_size;
   return aligned;
  }

bool GGReadStrategyTickSize(const string symbol, double &tick_size)
  {
   ResetLastError();
   return SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE, tick_size) &&
          MathIsValidNumber(tick_size) && tick_size > 0.0;
  }

bool GGPlanSwingStopAtTick(const MqlRates &rates[], const int count,
                          const GGStrategyConfig &config,
                          const ENUM_GG_SIGNAL_DIRECTION direction,
                          const double latest_atr, const double tick_size,
                          GGStrategySignal &signal)
  {
   if(count < config.swingLookbackBars || !MathIsValidNumber(latest_atr) ||
      latest_atr <= 0.0 || direction == GG_SIGNAL_NONE ||
      !MathIsValidNumber(tick_size) || tick_size <= 0.0) return false;
   double swing = direction == GG_SIGNAL_LONG ? DBL_MAX : -DBL_MAX;
   for(int i = count - config.swingLookbackBars; i < count; i++)
     {
      if(!GGValidRate(rates[i]) || rates[i].low <= 0.0) return false;
      if(direction == GG_SIGNAL_LONG) swing = MathMin(swing, rates[i].low);
      else swing = MathMax(swing, rates[i].high);
     }
   const double buffer = config.stopBufferATR * latest_atr;
   const double raw = direction == GG_SIGNAL_LONG ? swing - buffer : swing + buffer;
   if(!MathIsValidNumber(raw) || raw <= 0.0) return false;
   const double stop = GGOutwardPrice(raw, tick_size, direction);
   const double reference_close = rates[count - 1].close;
   if(!MathIsValidNumber(stop) || stop <= 0.0 ||
      (direction == GG_SIGNAL_LONG && stop >= reference_close) ||
      (direction == GG_SIGNAL_SHORT && stop <= reference_close)) return false;
   signal.swingPrice = swing;
   signal.stopLossPrice = stop;
   signal.stopDistanceFromClose = MathAbs(reference_close - stop);
   signal.stopDistanceATR = signal.stopDistanceFromClose / latest_atr;
   return MathIsValidNumber(signal.stopDistanceATR) &&
          signal.stopDistanceATR > 0.0;
  }

bool GGPlanSwingStop(const string symbol, const MqlRates &rates[],
                     const int count, const GGStrategyConfig &config,
                     const ENUM_GG_SIGNAL_DIRECTION direction,
                     const double latest_atr, GGStrategySignal &signal)
  {
   double tick_size = 0.0;
   if(!GGReadStrategyTickSize(symbol, tick_size)) return false;
   return GGPlanSwingStopAtTick(rates, count, config, direction,
                               latest_atr, tick_size, signal);
  }

// Research-only target. No TP order or position modification is created.
bool GGPlanResearchTarget(const string symbol,
                          const ENUM_GG_SIGNAL_DIRECTION direction,
                          const double entry, const double stop,
                          const double risk_reward, double &target)
  {
   if(!MathIsValidNumber(entry) || !MathIsValidNumber(stop) ||
      !MathIsValidNumber(risk_reward) || entry <= 0.0 || stop <= 0.0 ||
      risk_reward <= 0.0 ||
      (direction == GG_SIGNAL_LONG && stop >= entry) ||
      (direction == GG_SIGNAL_SHORT && stop <= entry)) return false;
   double tick_size = 0.0;
   if(!GGReadStrategyTickSize(symbol, tick_size)) return false;
   const double distance = MathAbs(entry - stop);
   const double raw = direction == GG_SIGNAL_LONG ?
      entry + distance * risk_reward : entry - distance * risk_reward;
   if(!MathIsValidNumber(raw) || raw <= 0.0) return false;
   // Target rounds away from entry; Phase 6 revalidates it before any demo request.
   target = direction == GG_SIGNAL_LONG ?
      MathCeil(raw / tick_size) * tick_size :
      MathFloor(raw / tick_size) * tick_size;
   if(direction == GG_SIGNAL_LONG && target < raw) target += tick_size;
   if(direction == GG_SIGNAL_SHORT && target > raw) target -= tick_size;
   return MathIsValidNumber(target) && target > 0.0 &&
          ((direction == GG_SIGNAL_LONG && target > entry) ||
           (direction == GG_SIGNAL_SHORT && target < entry));
  }

#endif
