#ifndef GOLDGUARD_EXECUTION_TRACKER_MQH
#define GOLDGUARD_EXECUTION_TRACKER_MQH

void GGMarkExecutionAttempt(GoldGuardRuntimeState &state, const string symbol,
                            const ulong magic, const GGStrategySignal &signal)
  {
   state.executionAttempted = true;
   state.lastExecutionSymbol = symbol;
   state.lastExecutionMagic = magic;
   state.lastExecutionSignalBarTime = signal.signalBarTime;
   state.lastExecutionDirection = signal.direction;
  }

void GGLogExecutionRejected(const GGStrategySignal &signal,
                            const string stage,
                            const GGExecutionResult &result,
                            const string detail,
                            GoldGuardLogger &logger)
  {
   logger.Warning("===== GOLDGUARD EXECUTION REJECTED =====");
   logger.Warning("Signal Bar: " +
                  TimeToString(signal.signalBarTime, TIME_DATE | TIME_MINUTES) +
                  "; Direction: " + GGSignalText(signal.direction) +
                  "; Stage: " + stage);
   logger.Warning("Reason: " + GGExecutionReasonText(result.reason) +
                  (detail == "" ? "" : "; Detail: " + detail) +
                  "; No retry will occur for this signal.");
  }

void GGTrackTradeTransaction(const MqlTradeTransaction &trans,
                             const MqlTradeRequest &request,
                             const MqlTradeResult &result,
                             const ulong magic,
                             GoldGuardLogger &logger)
  {
   if(trans.type == TRADE_TRANSACTION_REQUEST)
     {
      if(request.magic != magic ||
         (request.action != TRADE_ACTION_DEAL &&
          request.action != TRADE_ACTION_SLTP)) return;
      logger.Info("GoldGuard trade request transaction: action=" +
                  EnumToString(request.action) + "; position=" +
                  (string)request.position + "; retcode=" +
                  (string)result.retcode + "; request_id=" +
                  (string)result.request_id + "; order=" +
                  (string)result.order + "; deal=" + (string)result.deal +
                  "; comment=" + result.comment);
      return;
     }
   if(trans.type == TRADE_TRANSACTION_POSITION)
     {
      if(trans.position == 0 || !PositionSelectByTicket(trans.position) ||
         (ulong)PositionGetInteger(POSITION_MAGIC) != magic) return;
      logger.Info("GoldGuard position transaction: ticket=" +
                  (string)trans.position + "; symbol=" + trans.symbol +
                  "; volume=" + (string)trans.volume +
                  "; SL=" + (string)trans.price_sl +
                  "; TP=" + (string)trans.price_tp);
      return;
     }
   if(trans.type != TRADE_TRANSACTION_DEAL_ADD || trans.deal == 0) return;
   ResetLastError();
   if(!HistoryDealSelect(trans.deal)) return;
   ResetLastError();
   const long deal_magic = HistoryDealGetInteger(trans.deal, DEAL_MAGIC);
   if(GetLastError() != 0 || (ulong)deal_magic != magic) return;
   const long position_id = HistoryDealGetInteger(trans.deal, DEAL_POSITION_ID);
   const long deal_type = HistoryDealGetInteger(trans.deal, DEAL_TYPE);
   const double volume = HistoryDealGetDouble(trans.deal, DEAL_VOLUME);
   const double price = HistoryDealGetDouble(trans.deal, DEAL_PRICE);
   const string symbol = HistoryDealGetString(trans.deal, DEAL_SYMBOL);
   logger.Info("GoldGuard deal added: ticket=" + (string)trans.deal +
               "; position_id=" + (string)position_id +
               "; symbol=" + symbol + "; type=" + (string)deal_type +
               "; volume=" + (string)volume + "; price=" + (string)price);
  }

#endif
