#ifndef GOLDGUARD_VOLATILITY_FILTER_MQH
#define GOLDGUARD_VOLATILITY_FILTER_MQH

double GGTrueRange(const MqlRates &bar, const double previous_close)
  {
   return MathMax(bar.high - bar.low,
                  MathMax(MathAbs(bar.high - previous_close),
                          MathAbs(bar.low - previous_close)));
  }

bool GGRefreshVolatilityBaseline(const string symbol,
                                 const GGFilterConfig &config,
                                 GGFilterCache &cache)
  {
   cache.volatilityValid = false;
   cache.volatilitySamples = 0;
   cache.medianTrueRange = 0.0;
   cache.latestTrueRange = 0.0;
   // Oldest -> newest: N baseline TRs need N+1 bars; latest TR needs one more.
   const int count = config.volatilityLookbackBars + 2;
   MqlRates bars[];
   int error = 0;
   if(!GGGetClosedBars(symbol, GG_ENTRY_TIMEFRAME, count, bars, error))
      return false;
   double samples[];
   ArrayResize(samples, config.volatilityLookbackBars);
   for(int i = 1; i < count - 1; i++)
     {
      if(!MathIsValidNumber(bars[i - 1].close) || bars[i - 1].close <= 0.0 ||
         bars[i].high <= 0.0 || bars[i].low <= 0.0)
         return false;
      const double tr = GGTrueRange(bars[i], bars[i - 1].close);
      if(MathIsValidNumber(tr) && tr > 0.0)
         samples[cache.volatilitySamples++] = tr;
     }
   if(cache.volatilitySamples < config.minVolatilitySamples ||
      !MathIsValidNumber(bars[count - 2].close) ||
      bars[count - 2].close <= 0.0 ||
      bars[count - 1].high <= 0.0 || bars[count - 1].low <= 0.0)
      return false;
   cache.latestTrueRange = GGTrueRange(bars[count - 1], bars[count - 2].close);
   if(!MathIsValidNumber(cache.latestTrueRange) ||
      cache.latestTrueRange < 0.0) return false;
   cache.volatilityValid = GGFilterMedian(samples, cache.volatilitySamples,
                                          cache.medianTrueRange);
   return cache.volatilityValid;
  }

bool GGEvaluateVolatility(const GGFilterConfig &config,
                          const GGFilterCache &cache,
                          GGFilterDecision &decision)
  {
   if(!config.volatilityEnabled) return true;
   if(!cache.volatilityValid || cache.medianTrueRange <= 0.0)
     {
      decision.reason = GG_FILTER_REJECT_VOLATILITY_DATA_UNAVAILABLE;
      return false;
     }
   decision.latestTrueRange = cache.latestTrueRange;
   decision.medianTrueRange = cache.medianTrueRange;
   decision.volatilityRatio = cache.latestTrueRange / cache.medianTrueRange;
   if(!MathIsValidNumber(decision.volatilityRatio))
     {
      decision.reason = GG_FILTER_REJECT_VOLATILITY_DATA_UNAVAILABLE;
      return false;
     }
   if(decision.volatilityRatio > config.maxTrueRangeMedianMultiplier + 1e-10)
     {
      decision.reason = GG_FILTER_REJECT_VOLATILITY_TOO_HIGH;
      return false;
     }
   return true;
  }

#endif
