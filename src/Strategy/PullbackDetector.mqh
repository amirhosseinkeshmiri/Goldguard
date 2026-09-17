#ifndef GOLDGUARD_PULLBACK_DETECTOR_MQH
#define GOLDGUARD_PULLBACK_DETECTOR_MQH

ENUM_GG_STRATEGY_REASON GGCheckPullbackConditions(
   const ENUM_GG_SIGNAL_DIRECTION direction, const MqlRates &pullback,
   const MqlRates &confirmation, const double pullback_ema,
   const double confirmation_ema, const double pullback_atr,
   const GGStrategyConfig &config, GGPullbackResult &result)
  {
   result.direction = direction;
   result.pullbackBarTime = pullback.time;
   result.confirmationBarTime = confirmation.time;
   result.pullbackEma = pullback_ema;
   result.confirmationEma = confirmation_ema;
   result.pullbackAtr = pullback_atr;
   const double range = confirmation.high - confirmation.low;
   result.confirmationBodyRatio = range > 0.0 ?
      MathAbs(confirmation.close - confirmation.open) / range : 0.0;
   if(direction == GG_SIGNAL_LONG)
     {
      result.touchPassed = pullback.low <= pullback_ema;
      result.pullbackDepth = MathMax(0.0, (pullback_ema - pullback.close) / pullback_atr);
      result.depthPassed = pullback.close >=
         pullback_ema - config.maxPullbackDepthATR * pullback_atr;
      result.directionPassed = confirmation.close > confirmation.open;
      result.emaPassed = confirmation.close > confirmation_ema;
      result.breakPassed = confirmation.close > pullback.high;
     }
   else if(direction == GG_SIGNAL_SHORT)
     {
      result.touchPassed = pullback.high >= pullback_ema;
      result.pullbackDepth = MathMax(0.0, (pullback.close - pullback_ema) / pullback_atr);
      result.depthPassed = pullback.close <=
         pullback_ema + config.maxPullbackDepthATR * pullback_atr;
      result.directionPassed = confirmation.close < confirmation.open;
      result.emaPassed = confirmation.close < confirmation_ema;
      result.breakPassed = confirmation.close < pullback.low;
     }
   result.bodyPassed = range > 0.0 &&
      result.confirmationBodyRatio >= config.minConfirmationBodyRatio;
   if(!result.touchPassed) return GG_STRATEGY_NO_PULLBACK_TOUCH;
   if(!result.depthPassed) return GG_STRATEGY_PULLBACK_TOO_DEEP;
   if(!result.directionPassed) return GG_STRATEGY_CONFIRMATION_DIRECTION_FAILED;
   if(!result.emaPassed) return GG_STRATEGY_CONFIRMATION_EMA_FAILED;
   if(!result.breakPassed) return GG_STRATEGY_CONFIRMATION_BREAK_FAILED;
   if(!result.bodyPassed) return GG_STRATEGY_CONFIRMATION_BODY_WEAK;
   result.valid = true;
   return GG_STRATEGY_OK;
  }

ENUM_GG_STRATEGY_REASON GGEvaluateM15Pullback(
   const MqlRates &rates[], const int count,
   const GGStrategyConfig &config,
   const ENUM_GG_TREND_DIRECTION trend,
   GGPullbackResult &result)
  {
   ZeroMemory(result);
   const int confirmation_index = count - 1;
   const int pullback_index = count - 2;
   if(pullback_index < 0 || trend == GG_TREND_NONE)
      return GG_STRATEGY_NO_H1_TREND;
   double pullback_ema = 0.0, confirmation_ema = 0.0;
   double pullback_atr = 0.0, confirmation_atr = 0.0;
   if(!GGStrategyEMA(rates, count, config.m15PullbackEmaPeriod,
                     pullback_index, pullback_ema) ||
      !GGStrategyEMA(rates, count, config.m15PullbackEmaPeriod,
                     confirmation_index, confirmation_ema) ||
      !GGStrategyATR(rates, count, config.m15AtrPeriod,
                     pullback_index, pullback_atr) ||
      !GGStrategyATR(rates, count, config.m15AtrPeriod,
                     confirmation_index, confirmation_atr) ||
      pullback_atr <= 0.0 || confirmation_atr <= 0.0)
      return GG_STRATEGY_DATA_NOT_READY;
   const ENUM_GG_SIGNAL_DIRECTION direction = trend == GG_TREND_BULLISH ?
      GG_SIGNAL_LONG : GG_SIGNAL_SHORT;
   const ENUM_GG_STRATEGY_REASON reason = GGCheckPullbackConditions(
      direction, rates[pullback_index], rates[confirmation_index],
      pullback_ema, confirmation_ema, pullback_atr, config, result);
   result.confirmationAtr = confirmation_atr;
   return reason;
  }

#endif
