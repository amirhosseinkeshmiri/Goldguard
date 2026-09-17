#ifndef GOLDGUARD_TREND_DETECTOR_MQH
#define GOLDGUARD_TREND_DETECTOR_MQH

ENUM_GG_TREND_DIRECTION GGClassifyTrend(const double close_price,
                                        const double fast, const double previous_fast,
                                        const double slow, const double atr,
                                        const double minimum_separation_atr)
  {
   if(!MathIsValidNumber(close_price) || !MathIsValidNumber(fast) ||
      !MathIsValidNumber(previous_fast) || !MathIsValidNumber(slow) ||
      !MathIsValidNumber(atr) || atr <= 0.0) return GG_TREND_NONE;
   const double threshold = minimum_separation_atr * atr;
   if(close_price > fast && fast > slow && fast > previous_fast &&
      fast - slow >= threshold) return GG_TREND_BULLISH;
   if(close_price < fast && fast < slow && fast < previous_fast &&
      slow - fast >= threshold) return GG_TREND_BEARISH;
   return GG_TREND_NONE;
  }

bool GGEvaluateH1Trend(const MqlRates &rates[], const int count,
                       const GGStrategyConfig &config, GGTrendResult &result)
  {
   ZeroMemory(result);
   result.direction = GG_TREND_NONE;
   const int latest = count - 1;
   if(latest < 1 || !GGStrategyEMA(rates, count, config.h1FastEmaPeriod,
                                  latest, result.fastEma) ||
      !GGStrategyEMA(rates, count, config.h1FastEmaPeriod,
                     latest - 1, result.previousFastEma) ||
      !GGStrategyEMA(rates, count, config.h1SlowEmaPeriod,
                     latest, result.slowEma) ||
      !GGStrategyATR(rates, count, config.h1AtrPeriod,
                     latest, result.atr)) return false;
   result.h1Close = rates[latest].close;
   result.separation = MathAbs(result.fastEma - result.slowEma);
   result.separationATR = result.separation / result.atr;
   if(!MathIsValidNumber(result.separationATR)) return false;
   result.direction = GGClassifyTrend(result.h1Close, result.fastEma,
                                      result.previousFastEma, result.slowEma,
                                      result.atr, config.minTrendSeparationATR);
   return true;
  }

#endif
