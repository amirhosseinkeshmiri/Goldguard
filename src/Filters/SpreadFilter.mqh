#ifndef GOLDGUARD_SPREAD_FILTER_MQH
#define GOLDGUARD_SPREAD_FILTER_MQH

// Sorts a small local sample array. Both baselines use this exact definition.
bool GGFilterMedian(double &samples[], const int count, double &median)
  {
   if(count < 1) return false;
   ArrayResize(samples, count);
   ArraySort(samples);
   median = (count % 2 == 1) ? samples[count / 2] :
            (samples[count / 2 - 1] + samples[count / 2]) / 2.0;
   return MathIsValidNumber(median) && median > 0.0;
  }

bool GGRefreshSpreadBaseline(const string symbol, const GGFilterConfig &config,
                             GGFilterCache &cache)
  {
   cache.spreadValid = false;
   cache.spreadSamples = 0;
   cache.medianSpreadPoints = 0.0;
   MqlRates bars[];
   int error = 0;
   if(!GGGetClosedBars(symbol, GG_ENTRY_TIMEFRAME,
                       config.spreadLookbackBars, bars, error))
      return false;
   double samples[];
   ArrayResize(samples, config.spreadLookbackBars);
   for(int i = 0; i < config.spreadLookbackBars; i++)
      if(bars[i].spread > 0)
         samples[cache.spreadSamples++] = (double)bars[i].spread;
   if(cache.spreadSamples < config.minSpreadSamples) return false;
   cache.spreadValid = GGFilterMedian(samples, cache.spreadSamples,
                                     cache.medianSpreadPoints);
   return cache.spreadValid;
  }

bool GGEvaluateSpread(const string symbol, const GGFilterConfig &config,
                      const GGFilterCache &cache, GGFilterDecision &decision)
  {
   if(!config.spreadEnabled) return true;
   MqlTick tick;
   ResetLastError();
   if(!SymbolInfoTick(symbol, tick))
     {
      decision.reason = GG_FILTER_REJECT_INVALID_TICK;
      return false;
     }
   double point = 0.0;
   ResetLastError();
   if(!SymbolInfoDouble(symbol, SYMBOL_POINT, point) ||
      !MathIsValidNumber(tick.bid) || !MathIsValidNumber(tick.ask) ||
      !MathIsValidNumber(point) || tick.time <= 0 || tick.bid <= 0.0 ||
      tick.ask <= 0.0 || tick.ask < tick.bid || point <= 0.0)
     {
      decision.reason = GG_FILTER_REJECT_INVALID_TICK;
      return false;
     }
   decision.currentSpreadPoints = (tick.ask - tick.bid) / point;
   if(!MathIsValidNumber(decision.currentSpreadPoints) ||
      decision.currentSpreadPoints < 0.0)
     {
      decision.reason = GG_FILTER_REJECT_INVALID_TICK;
      return false;
     }
   if(!cache.spreadValid)
     {
      decision.reason = GG_FILTER_REJECT_SPREAD_DATA_UNAVAILABLE;
      return false;
     }
   decision.medianSpreadPoints = cache.medianSpreadPoints;
   decision.adaptiveSpreadLimitPoints = cache.medianSpreadPoints *
                                         config.maxSpreadMedianMultiplier;
   decision.absoluteSpreadLimitPoints = config.maxSpreadPoints;
   if(!MathIsValidNumber(decision.adaptiveSpreadLimitPoints) ||
      decision.currentSpreadPoints > decision.adaptiveSpreadLimitPoints + 1e-8 ||
      (config.maxSpreadPoints > 0.0 &&
       decision.currentSpreadPoints > config.maxSpreadPoints + 1e-8))
     {
      decision.reason = GG_FILTER_REJECT_SPREAD_TOO_HIGH;
      return false;
     }
   return true;
  }

// Diagnostic read only; it cannot turn a rejected decision into a pass.
bool GGReadCurrentSpreadPoints(const string symbol, double &spread_points)
  {
   MqlTick tick;
   double point = 0.0;
   ResetLastError();
   if(!SymbolInfoTick(symbol, tick) ||
      !SymbolInfoDouble(symbol, SYMBOL_POINT, point) ||
      !MathIsValidNumber(tick.bid) || !MathIsValidNumber(tick.ask) ||
      !MathIsValidNumber(point) || tick.bid <= 0.0 || tick.ask < tick.bid ||
      point <= 0.0) return false;
   spread_points = (tick.ask - tick.bid) / point;
   return MathIsValidNumber(spread_points) && spread_points >= 0.0;
  }

#endif
