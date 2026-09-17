#ifndef GOLDGUARD_STRATEGY_MATH_MQH
#define GOLDGUARD_STRATEGY_MATH_MQH

// Rates are validated, closed, and ordered oldest to newest. The seed is the
// SMA of closes [0..period-1]; only closes through target_index are read.
bool GGStrategyEMA(const MqlRates &rates[], const int count, const int period,
                   const int target_index, double &value)
  {
   if(period < 2 || count < period || target_index < period - 1 ||
      target_index >= count) return false;
   double sum = 0.0;
   for(int i = 0; i < period; i++)
     {
      if(!GGValidRate(rates[i]) || rates[i].close <= 0.0) return false;
      sum += rates[i].close;
     }
   value = sum / period;
   const double alpha = 2.0 / (period + 1.0);
   for(int i = period; i <= target_index; i++)
     {
      if(!GGValidRate(rates[i]) || rates[i].close <= 0.0) return false;
      value = alpha * rates[i].close + (1.0 - alpha) * value;
     }
   return MathIsValidNumber(value) && value > 0.0;
  }

double GGStrategyTrueRange(const MqlRates &bar, const double previous_close)
  {
   return MathMax(bar.high - bar.low,
                  MathMax(MathAbs(bar.high - previous_close),
                          MathAbs(bar.low - previous_close)));
  }

// Wilder seed = SMA of first period TRs at indices [1..period]. Thereafter
// ATR = (previous ATR * (period - 1) + current TR) / period.
bool GGStrategyATR(const MqlRates &rates[], const int count, const int period,
                   const int target_index, double &value)
  {
   if(period < 2 || count < period + 1 || target_index < period ||
      target_index >= count) return false;
   double sum = 0.0;
   for(int i = 1; i <= period; i++)
     {
      if(!GGValidRate(rates[i - 1]) || !GGValidRate(rates[i]) ||
         rates[i - 1].close <= 0.0 || rates[i].low <= 0.0) return false;
      const double tr = GGStrategyTrueRange(rates[i], rates[i - 1].close);
      if(!MathIsValidNumber(tr) || tr < 0.0) return false;
      sum += tr;
     }
   value = sum / period;
   for(int i = period + 1; i <= target_index; i++)
     {
      if(!GGValidRate(rates[i - 1]) || !GGValidRate(rates[i]) ||
         rates[i - 1].close <= 0.0 || rates[i].low <= 0.0) return false;
      const double tr = GGStrategyTrueRange(rates[i], rates[i - 1].close);
      if(!MathIsValidNumber(tr) || tr < 0.0) return false;
      value = (value * (period - 1) + tr) / period;
     }
   return MathIsValidNumber(value) && value > 0.0;
  }

#endif
