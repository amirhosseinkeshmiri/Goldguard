#ifndef GOLDGUARD_POSITION_SIZER_MQH
#define GOLDGUARD_POSITION_SIZER_MQH

bool GGAlignedToTick(const double price, const double tick_size)
  {
   if(!MathIsValidNumber(price) || !MathIsValidNumber(tick_size) ||
      tick_size <= 0.0) return false;
   const double nearest = MathRound(price / tick_size) * tick_size;
   return MathAbs(price - nearest) <= tick_size * 0.000001;
  }

bool GGReadSizingProperties(const string symbol, double &volume_min,
                            double &volume_max, double &volume_step,
                            double &volume_limit, double &point,
                            double &tick_size, long &stops_level,
                            long &trade_mode, long &order_mode,
                            GoldGuardLogger &logger)
  {
   ResetLastError();
   const bool ok =
      SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN, volume_min) &&
      SymbolInfoDouble(symbol, SYMBOL_VOLUME_MAX, volume_max) &&
      SymbolInfoDouble(symbol, SYMBOL_VOLUME_STEP, volume_step) &&
      SymbolInfoDouble(symbol, SYMBOL_VOLUME_LIMIT, volume_limit) &&
      SymbolInfoDouble(symbol, SYMBOL_POINT, point) &&
      SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE, tick_size) &&
      SymbolInfoInteger(symbol, SYMBOL_TRADE_STOPS_LEVEL, stops_level) &&
      SymbolInfoInteger(symbol, SYMBOL_TRADE_MODE, trade_mode) &&
      SymbolInfoInteger(symbol, SYMBOL_ORDER_MODE, order_mode);
   if(!ok)
     {
      logger.Warning("Risk symbol properties unavailable for " + symbol +
                     "; error " + IntegerToString(GetLastError()));
      return false;
     }
   return MathIsValidNumber(volume_min) && MathIsValidNumber(volume_max) &&
          MathIsValidNumber(volume_step) && MathIsValidNumber(volume_limit) &&
          MathIsValidNumber(point) && MathIsValidNumber(tick_size) &&
          volume_min > 0.0 && volume_max >= volume_min &&
          volume_step > 0.0 && volume_limit >= 0.0 &&
          point > 0.0 && tick_size > 0.0 && stops_level >= 0;
  }

bool GGDirectionalExposure(const string symbol, const ENUM_ORDER_TYPE direction,
                           double &occupied, GoldGuardLogger &logger)
  {
   occupied = 0.0;
   for(int i = 0; i < PositionsTotal(); i++)
     {
      ResetLastError();
      const ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || !PositionSelectByTicket(ticket))
        {
         logger.Warning("Risk position volume read failed; error " +
                        IntegerToString(GetLastError()));
         return false;
        }
      string position_symbol = "";
      long side = 0;
      double position_volume = 0.0;
      ResetLastError();
      if(!PositionGetString(POSITION_SYMBOL, position_symbol) ||
         !PositionGetInteger(POSITION_TYPE, side) ||
         !PositionGetDouble(POSITION_VOLUME, position_volume))
        {
         logger.Warning("Risk position properties unavailable; error " +
                        IntegerToString(GetLastError()));
         return false;
        }
      if(position_symbol != symbol) continue;
      if((direction == ORDER_TYPE_BUY && side == POSITION_TYPE_BUY) ||
         (direction == ORDER_TYPE_SELL && side == POSITION_TYPE_SELL))
         occupied += position_volume;
     }
   for(int i = 0; i < OrdersTotal(); i++)
     {
      ResetLastError();
      const ulong ticket = OrderGetTicket(i);
      if(ticket == 0 || !OrderSelect(ticket))
        {
         logger.Warning("Risk pending-order volume read failed; error " +
                        IntegerToString(GetLastError()));
         return false;
        }
      string order_symbol = "";
      long type = 0;
      double order_volume = 0.0;
      ResetLastError();
      if(!OrderGetString(ORDER_SYMBOL, order_symbol) ||
         !OrderGetInteger(ORDER_TYPE, type) ||
         !OrderGetDouble(ORDER_VOLUME_CURRENT, order_volume))
        {
         logger.Warning("Risk pending-order properties unavailable; error " +
                        IntegerToString(GetLastError()));
         return false;
        }
      if(order_symbol != symbol) continue;
      const bool buy_side = type == ORDER_TYPE_BUY || type == ORDER_TYPE_BUY_LIMIT ||
                            type == ORDER_TYPE_BUY_STOP || type == ORDER_TYPE_BUY_STOP_LIMIT;
      const bool sell_side = type == ORDER_TYPE_SELL || type == ORDER_TYPE_SELL_LIMIT ||
                             type == ORDER_TYPE_SELL_STOP || type == ORDER_TYPE_SELL_STOP_LIMIT;
      if((direction == ORDER_TYPE_BUY && buy_side) ||
         (direction == ORDER_TYPE_SELL && sell_side))
         occupied += order_volume;
     }
   return MathIsValidNumber(occupied) && occupied >= 0.0;
  }

bool GGEstimateStopLoss(const GGRiskCandidate &candidate, const double volume,
                        double &loss, GoldGuardLogger &logger)
  {
   double profit = 0.0;
   ResetLastError();
   if(!OrderCalcProfit(candidate.orderType, candidate.symbol, volume,
                       candidate.entryPrice, candidate.stopLossPrice, profit))
     {
      logger.Warning("OrderCalcProfit failed; symbol=" + candidate.symbol +
                     " volume=" + (string)volume +
                     " entry=" + (string)candidate.entryPrice +
                     " stop=" + (string)candidate.stopLossPrice +
                     " error=" + IntegerToString(GetLastError()));
      return false;
     }
   if(!MathIsValidNumber(profit) || profit >= 0.0) return false;
   loss = -profit;
   return MathIsValidNumber(loss) && loss > 0.0;
  }

bool GGSizeHypotheticalPosition(const GGRiskCandidate &candidate,
                                const double allowed_risk_money,
                                const double equity,
                                const double risk_percent,
                                GGRiskDecision &decision,
                                GoldGuardLogger &logger)
  {
   if(candidate.symbol == "" || candidate.symbol != _Symbol)
     {
      decision.reason = GG_RISK_REJECT_INVALID_SYMBOL;
      return false;
     }
   if(candidate.orderType != ORDER_TYPE_BUY && candidate.orderType != ORDER_TYPE_SELL)
     {
      decision.reason = GG_RISK_REJECT_INVALID_ORDER_TYPE;
      return false;
     }
   if(!MathIsValidNumber(candidate.entryPrice) || candidate.entryPrice <= 0.0)
     {
      decision.reason = GG_RISK_REJECT_INVALID_ENTRY;
      return false;
     }
   if(!MathIsValidNumber(candidate.stopLossPrice) || candidate.stopLossPrice <= 0.0)
     {
      decision.reason = GG_RISK_REJECT_INVALID_STOP;
      return false;
     }
   if((candidate.orderType == ORDER_TYPE_BUY &&
       candidate.stopLossPrice >= candidate.entryPrice) ||
      (candidate.orderType == ORDER_TYPE_SELL &&
       candidate.stopLossPrice <= candidate.entryPrice))
     {
      decision.reason = GG_RISK_REJECT_INVALID_STOP_DIRECTION;
      return false;
     }
   double volume_min = 0, volume_max = 0, volume_step = 0;
   double volume_limit = 0, point = 0, tick_size = 0;
   long stops_level = 0, trade_mode = 0, order_mode = 0;
   if(!GGReadSizingProperties(candidate.symbol, volume_min, volume_max,
                              volume_step, volume_limit, point, tick_size,
                              stops_level, trade_mode, order_mode, logger) ||
      trade_mode != SYMBOL_TRADE_MODE_FULL ||
      (order_mode & SYMBOL_ORDER_MARKET) == 0)
     {
      decision.reason = GG_RISK_REJECT_INVALID_SYMBOL;
      return false;
     }
   decision.brokerVolumeMin = volume_min;
   decision.brokerVolumeMax = volume_max;
   decision.brokerVolumeStep = volume_step;
   const double distance = MathAbs(candidate.entryPrice - candidate.stopLossPrice);
   if(stops_level > 0 && distance + point * 0.00000001 < stops_level * point)
     {
      decision.reason = GG_RISK_REJECT_STOP_TOO_CLOSE;
      return false;
     }
   if(!GGAlignedToTick(candidate.entryPrice, tick_size) ||
      !GGAlignedToTick(candidate.stopLossPrice, tick_size))
     {
      decision.reason = GG_RISK_REJECT_PRICE_ALIGNMENT;
      return false;
     }
   double min_loss = 0.0;
   if(!GGEstimateStopLoss(candidate, volume_min, min_loss, logger))
     {
      decision.reason = GG_RISK_REJECT_PROFIT_CALC_FAILED;
      return false;
     }
   const double tolerance = MathMax(0.00000001, allowed_risk_money * 0.0000000001);
   if(min_loss > allowed_risk_money + tolerance)
     {
      decision.estimatedLossMoney = min_loss;
      decision.reason = GG_RISK_REJECT_MIN_VOLUME_EXCEEDS_RISK;
      return false;
     }
   decision.rawVolume = allowed_risk_money / min_loss * volume_min;
   if(!MathIsValidNumber(decision.rawVolume) ||
      decision.rawVolume + volume_step * 0.00000001 < volume_min)
     {
      decision.reason = GG_RISK_REJECT_INVALID_VOLUME;
      return false;
     }
   double cap = MathMin(decision.rawVolume, volume_max);
   if(volume_limit > 0.0)
     {
      double occupied = 0.0;
      if(!GGDirectionalExposure(candidate.symbol, candidate.orderType, occupied, logger))
        {
         decision.reason = GG_RISK_REJECT_INVALID_VOLUME;
         return false;
        }
      cap = MathMin(cap, volume_limit - occupied);
     }
   if(cap + volume_step * 0.00000001 < volume_min)
     {
      decision.reason = GG_RISK_REJECT_INVALID_VOLUME;
      return false;
     }
   long steps = (long)MathFloor((cap - volume_min) / volume_step + 0.0000000001);
   if(steps < 0)
     {
      decision.reason = GG_RISK_REJECT_INVALID_VOLUME;
      return false;
     }
   // At most 128 downward adjustments. Failure to prove safety rejects.
   for(int attempt = 0; attempt < 128 && steps >= 0; attempt++, steps--)
     {
      const double volume = volume_min + (double)steps * volume_step;
      if(volume > cap + volume_step * 0.00000001 ||
         volume > volume_max + volume_step * 0.00000001)
         continue;
      double loss = 0.0;
      if(!GGEstimateStopLoss(candidate, volume, loss, logger))
        {
         decision.reason = GG_RISK_REJECT_PROFIT_CALC_FAILED;
         return false;
        }
      const double estimated_percent = loss / equity * 100.0;
      if(loss <= allowed_risk_money + tolerance &&
         estimated_percent <= risk_percent + 0.0000000001)
        {
         decision.finalVolume = volume;
         decision.estimatedLossMoney = loss;
         decision.estimatedRiskPercent = estimated_percent;
         decision.reason = GG_RISK_OK;
         decision.approved = true;
         return true;
        }
     }
   decision.reason = GG_RISK_REJECT_INVALID_VOLUME;
   return false;
  }

#endif
