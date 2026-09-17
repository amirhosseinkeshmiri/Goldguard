#ifndef GOLDGUARD_POSITION_STATE_MQH
#define GOLDGUARD_POSITION_STATE_MQH

bool GGValidPositionManagerConfig(const GGPositionManagerConfig &config)
  {
   return MathIsValidNumber(config.breakEvenTriggerR) &&
          config.breakEvenTriggerR > 0.0 && config.breakEvenTriggerR <= 10.0 &&
          MathIsValidNumber(config.breakEvenOffsetR) &&
          config.breakEvenOffsetR >= 0.0 && config.breakEvenOffsetR <= 5.0 &&
          config.breakEvenOffsetR < config.breakEvenTriggerR &&
          MathIsValidNumber(config.trailingStartR) &&
          config.trailingStartR > 0.0 && config.trailingStartR <= 10.0 &&
          config.trailingSwingLookbackBars >= 2 &&
          config.trailingSwingLookbackBars <= 100 &&
          MathIsValidNumber(config.trailingBufferATR) &&
          config.trailingBufferATR >= 0.0 && config.trailingBufferATR <= 5.0 &&
          config.monitorSeconds >= 1 && config.monitorSeconds <= 60;
  }

double GGPositionR(const ENUM_POSITION_TYPE type, const double open_price,
                   const double initial_risk, const double bid, const double ask)
  {
   if(initial_risk <= 0.0 || open_price <= 0.0 || bid <= 0.0 || ask <= 0.0 ||
      !MathIsValidNumber(initial_risk) || !MathIsValidNumber(bid) ||
      !MathIsValidNumber(ask) || ask < bid) return -DBL_MAX;
   if(type == POSITION_TYPE_BUY) return (bid - open_price) / initial_risk;
   if(type == POSITION_TYPE_SELL) return (open_price - ask) / initial_risk;
   return -DBL_MAX;
  }

bool GGStopImproves(const ENUM_POSITION_TYPE type, const double current_sl,
                    const double candidate, const double tick_size)
  {
   if(current_sl <= 0.0 || candidate <= 0.0 || tick_size <= 0.0 ||
      !MathIsValidNumber(candidate)) return false;
   if(type == POSITION_TYPE_BUY)
      return candidate > current_sl + tick_size * 0.5;
   if(type == POSITION_TYPE_SELL)
      return candidate < current_sl - tick_size * 0.5;
   return false;
  }

double GGAlignSaferStop(const ENUM_POSITION_TYPE type, const double raw,
                        const double tick_size)
  {
   if(raw <= 0.0 || tick_size <= 0.0 || !MathIsValidNumber(raw)) return 0.0;
   // BUY rounds down, SELL rounds up: alignment never promises more than planned.
   if(type == POSITION_TYPE_BUY)
      return MathFloor(raw / tick_size + 1e-9) * tick_size;
   if(type == POSITION_TYPE_SELL)
      return MathCeil(raw / tick_size - 1e-9) * tick_size;
   return 0.0;
  }

bool GGPositionMathSelfCheck()
  {
   GGManagedPosition sample;
   ZeroMemory(sample);
   sample.ticket = 77;
   sample.symbol = "XAUUSD";
   sample.currentTP = 120.0;
   MqlTradeRequest request;
   ZeroMemory(request);
   request.action = TRADE_ACTION_SLTP;
   request.symbol = sample.symbol;
   request.position = sample.ticket;
   request.sl = 105.0;
   request.tp = sample.currentTP;
   request.magic = 123;
   return request.action == TRADE_ACTION_SLTP &&
          request.position == 77 && request.tp == 120.0 &&
          MathAbs(GGPositionR(POSITION_TYPE_BUY, 100.0, 10.0,
                               110.0, 110.1) - 1.0) < 1e-9 &&
          MathAbs(GGPositionR(POSITION_TYPE_SELL, 100.0, 10.0,
                               89.9, 90.0) - 1.0) < 1e-9 &&
          !GGStopImproves(POSITION_TYPE_BUY, 105.0, 103.0, 0.01) &&
          !GGStopImproves(POSITION_TYPE_SELL, 95.0, 97.0, 0.01) &&
          GGStopImproves(POSITION_TYPE_BUY, 100.0, 101.0, 0.01) &&
          GGStopImproves(POSITION_TYPE_SELL, 100.0, 99.0, 0.01) &&
          MathAbs(GGAlignSaferStop(POSITION_TYPE_BUY, 100.06, 0.1) - 100.0) < 1e-9 &&
          MathAbs(GGAlignSaferStop(POSITION_TYPE_SELL, 99.94, 0.1) - 100.0) < 1e-9;
  }

bool GGReadManagedPosition(const ulong ticket, const ulong magic,
                           GGManagedPosition &position)
  {
   if(!PositionSelectByTicket(ticket) ||
      (ulong)PositionGetInteger(POSITION_MAGIC) != magic) return false;
   position.ticket = ticket;
   position.identifier = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
   position.symbol = PositionGetString(POSITION_SYMBOL);
   position.type = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
   position.magic = PositionGetInteger(POSITION_MAGIC);
   position.openTime = (datetime)PositionGetInteger(POSITION_TIME);
   position.volume = PositionGetDouble(POSITION_VOLUME);
   position.openPrice = PositionGetDouble(POSITION_PRICE_OPEN);
   position.currentPrice = PositionGetDouble(POSITION_PRICE_CURRENT);
   position.currentSL = PositionGetDouble(POSITION_SL);
   position.currentTP = PositionGetDouble(POSITION_TP);
   return position.identifier > 0 && position.symbol != "" &&
          (position.type == POSITION_TYPE_BUY ||
           position.type == POSITION_TYPE_SELL) &&
          MathIsValidNumber(position.openPrice) && position.openPrice > 0.0 &&
          MathIsValidNumber(position.volume) && position.volume > 0.0;
  }

string GGPositionTypeText(const ENUM_POSITION_TYPE type)
  {
   if(type == POSITION_TYPE_BUY) return "BUY";
   if(type == POSITION_TYPE_SELL) return "SELL";
   return "UNKNOWN";
  }

bool GGAnyOwnedPositionMissingStop(const ulong magic)
  {
   for(int i = 0; i < PositionsTotal(); i++)
     {
      const ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || !PositionSelectByTicket(ticket)) return true;
      if((ulong)PositionGetInteger(POSITION_MAGIC) != magic) continue;
      const double stop = PositionGetDouble(POSITION_SL);
      if(!MathIsValidNumber(stop) || stop <= 0.0) return true;
     }
   return false;
  }

#endif
