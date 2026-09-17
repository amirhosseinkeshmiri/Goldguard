#ifndef GOLDGUARD_POSITION_RECOVERY_MQH
#define GOLDGUARD_POSITION_RECOVERY_MQH

string GGDealExitReasonText(const long reason)
  {
   if(reason == DEAL_REASON_SL) return "STOP_LOSS";
   if(reason == DEAL_REASON_TP) return "TAKE_PROFIT";
   if(reason == DEAL_REASON_EXPERT) return "EXPERT";
   if(reason == DEAL_REASON_CLIENT) return "CLIENT";
   if(reason == DEAL_REASON_MOBILE) return "MOBILE";
   if(reason == DEAL_REASON_WEB) return "WEB";
   if(reason == DEAL_REASON_SO) return "STOP_OUT";
   return "OTHER(" + (string)reason + ")";
  }

// An opening order and all entry deals must describe one unambiguous lifecycle.
// Current POSITION_SL is deliberately never used as the original stop.
bool GGRecoverInitialPositionState(GGManagedPosition &position,
                                   const ulong magic,
                                   GoldGuardLogger &logger)
  {
   position.lastRecoveryAttemptTime = TimeCurrent();
   position.initialStateRecovered = false;
   position.initialOpenPrice = 0.0;
   position.initialSL = 0.0;
   position.initialTP = 0.0;
   position.initialRiskDistance = 0.0;
   ResetLastError();
   if(!HistorySelectByPosition(position.identifier))
     {
      logger.Warning("POSITION_INITIAL_RISK_UNAVAILABLE: history selection failed; identifier=" +
                     (string)position.identifier + "; error=" + IntegerToString(GetLastError()));
      return false;
     }
   ulong opening_order = 0;
   double entry_volume = 0.0;
   double weighted_entry = 0.0;
   const long expected_deal_type = position.type == POSITION_TYPE_BUY ?
                                   DEAL_TYPE_BUY : DEAL_TYPE_SELL;
   for(int i = 0; i < HistoryDealsTotal(); i++)
     {
      const ulong deal = HistoryDealGetTicket(i);
      if(deal == 0) return false;
      const long entry = HistoryDealGetInteger(deal, DEAL_ENTRY);
      if(entry == DEAL_ENTRY_INOUT)
        {
         logger.Warning("POSITION_INITIAL_RISK_UNAVAILABLE: reversed netting lifecycle; identifier=" +
                        (string)position.identifier);
         return false;
        }
      if(entry != DEAL_ENTRY_IN) continue;
      const ulong deal_order = (ulong)HistoryDealGetInteger(deal, DEAL_ORDER);
      if((ulong)HistoryDealGetInteger(deal, DEAL_MAGIC) != magic ||
         HistoryDealGetInteger(deal, DEAL_TYPE) != expected_deal_type ||
         deal_order == 0 ||
         (opening_order != 0 && opening_order != deal_order))
        {
         logger.Warning("POSITION_INITIAL_RISK_UNAVAILABLE: ambiguous entry deals; identifier=" +
                        (string)position.identifier);
         return false;
        }
      const double volume = HistoryDealGetDouble(deal, DEAL_VOLUME);
      const double price = HistoryDealGetDouble(deal, DEAL_PRICE);
      if(volume <= 0.0 || price <= 0.0 || !MathIsValidNumber(price)) return false;
      opening_order = deal_order;
      entry_volume += volume;
      weighted_entry += volume * price;
     }
   if(opening_order == 0 || entry_volume <= 0.0)
     {
      logger.Warning("POSITION_INITIAL_RISK_UNAVAILABLE: opening deal absent; identifier=" +
                     (string)position.identifier);
      return false;
     }
   bool order_found = false;
   double order_volume = 0.0;
   long order_setup = 0;
   for(int i = 0; i < HistoryOrdersTotal(); i++)
     {
      const ulong order = HistoryOrderGetTicket(i);
      if(order != opening_order) continue;
      if((ulong)HistoryOrderGetInteger(order, ORDER_MAGIC) != magic ||
         (ulong)HistoryOrderGetInteger(order, ORDER_POSITION_ID) != position.identifier ||
         HistoryOrderGetString(order, ORDER_SYMBOL) != position.symbol ||
         HistoryOrderGetInteger(order, ORDER_TYPE) !=
            (position.type == POSITION_TYPE_BUY ? ORDER_TYPE_BUY : ORDER_TYPE_SELL))
         break;
      position.initialSL = HistoryOrderGetDouble(order, ORDER_SL);
      position.initialTP = HistoryOrderGetDouble(order, ORDER_TP);
      order_volume = HistoryOrderGetDouble(order, ORDER_VOLUME_INITIAL);
      order_setup = HistoryOrderGetInteger(order, ORDER_TIME_SETUP);
      // ORDER_PRICE_OPEN may be zero on a Market Execution opening request.
      const double requested_price = HistoryOrderGetDouble(order, ORDER_PRICE_OPEN);
      if(!MathIsValidNumber(requested_price) || requested_price < 0.0)
         break;
      order_found = true;
      break;
     }
   position.initialOpenPrice = weighted_entry / entry_volume;
   double tick_size = 0.0;
   if(!order_found || !MathIsValidNumber(order_volume) ||
      order_volume <= 0.0 ||
      entry_volume > order_volume + 1e-7 || order_setup <= 0 ||
      !MathIsValidNumber(position.initialSL) ||
      !MathIsValidNumber(position.initialTP) ||
      position.initialSL <= 0.0 || position.initialTP <= 0.0 ||
      !SymbolInfoDouble(position.symbol, SYMBOL_TRADE_TICK_SIZE, tick_size) ||
      tick_size <= 0.0 ||
      MathAbs(position.openPrice - position.initialOpenPrice) > tick_size * 0.5)
     {
      logger.Warning("POSITION_INITIAL_RISK_UNAVAILABLE: opening order/SL/TP or entry price mismatch; identifier=" +
                     (string)position.identifier);
      return false;
     }
   position.initialRiskDistance = position.type == POSITION_TYPE_BUY ?
      position.initialOpenPrice - position.initialSL :
      position.initialSL - position.initialOpenPrice;
   if(!MathIsValidNumber(position.initialRiskDistance) ||
      position.initialRiskDistance <= 0.0 ||
      (position.type == POSITION_TYPE_BUY &&
       position.initialTP <= position.initialOpenPrice) ||
      (position.type == POSITION_TYPE_SELL &&
       position.initialTP >= position.initialOpenPrice))
     {
      logger.Warning("POSITION_INITIAL_RISK_UNAVAILABLE: invalid original protection; identifier=" +
                     (string)position.identifier);
      return false;
     }
   position.initialStateRecovered = true;
   return true;
  }

void GGLogRecoveredPosition(const GGManagedPosition &position,
                            const GGPositionManagerConfig &config,
                            GoldGuardLogger &logger)
  {
   MqlTick tick;
   int error = 0;
   double current_r = -DBL_MAX;
   if(position.initialStateRecovered &&
      GGGetCurrentTick(position.symbol, tick, error))
      current_r = GGPositionR(position.type, position.initialOpenPrice,
                              position.initialRiskDistance, tick.bid, tick.ask);
   logger.Info("===== GOLDGUARD POSITION RECOVERED =====");
   logger.Info("Ticket/Identifier: " + (string)position.ticket + "/" +
               (string)position.identifier + "; Symbol: " + position.symbol +
               "; Type: " + GGPositionTypeText(position.type) +
               "; Volume: " + (string)position.volume);
   logger.Info("Open Price: " + (string)position.openPrice +
               "; Current SL/TP: " + (string)position.currentSL + "/" +
               (string)position.currentTP);
   logger.Info("Recovered Initial SL/TP: " + (string)position.initialSL + "/" +
               (string)position.initialTP + "; Initial Risk Distance: " +
               (string)position.initialRiskDistance +
               "; Current R: " + (current_r == -DBL_MAX ? "UNAVAILABLE" : (string)current_r));
   logger.Info("Break-Even Enabled: " + (config.breakEvenEnabled ? "YES" : "NO") +
               "; Trailing Enabled: " + (config.trailingEnabled ? "YES" : "NO") +
               "; Management State: " +
               (position.initialStateRecovered && position.currentSL > 0.0 ?
                "READY" : "LIMITED"));
  }

void GGLogManagedPositionExit(const GGManagedPosition &position,
                              GoldGuardLogger &logger)
  {
   if(!HistorySelectByPosition(position.identifier))
     {
      logger.Warning("GoldGuard position disappeared; identifier=" +
                     (string)position.identifier + "; exit history unavailable");
      return;
     }
   ulong latest_deal = 0;
   long latest_time = 0;
   long latest_reason = -1;
   for(int i = 0; i < HistoryDealsTotal(); i++)
     {
      const ulong deal = HistoryDealGetTicket(i);
      const long entry = HistoryDealGetInteger(deal, DEAL_ENTRY);
      if(entry != DEAL_ENTRY_OUT && entry != DEAL_ENTRY_OUT_BY &&
         entry != DEAL_ENTRY_INOUT) continue;
      const long when = HistoryDealGetInteger(deal, DEAL_TIME_MSC);
      if(when >= latest_time)
        {
         latest_time = when;
         latest_deal = deal;
         latest_reason = HistoryDealGetInteger(deal, DEAL_REASON);
        }
     }
   logger.Info("GoldGuard position exit observed: identifier=" +
               (string)position.identifier + "; last ticket=" +
               (string)position.ticket + "; deal=" + (string)latest_deal +
               "; reason=" + GGDealExitReasonText(latest_reason));
  }

#endif
