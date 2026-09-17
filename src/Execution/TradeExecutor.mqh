#ifndef GOLDGUARD_TRADE_EXECUTOR_MQH
#define GOLDGUARD_TRADE_EXECUTOR_MQH

string GGServerRetcodeText(const uint code)
  {
   switch(code)
     {
      case TRADE_RETCODE_REQUOTE: return "REQUOTE";
      case TRADE_RETCODE_REJECT: return "REJECT";
      case TRADE_RETCODE_CANCEL: return "CANCEL";
      case TRADE_RETCODE_PLACED: return "PLACED";
      case TRADE_RETCODE_DONE: return "DONE";
      case TRADE_RETCODE_DONE_PARTIAL: return "DONE_PARTIAL";
      case TRADE_RETCODE_ERROR: return "ERROR";
      case TRADE_RETCODE_TIMEOUT: return "TIMEOUT";
      case TRADE_RETCODE_INVALID: return "INVALID";
      case TRADE_RETCODE_INVALID_VOLUME: return "INVALID_VOLUME";
      case TRADE_RETCODE_INVALID_PRICE: return "INVALID_PRICE";
      case TRADE_RETCODE_INVALID_STOPS: return "INVALID_STOPS";
      case TRADE_RETCODE_TRADE_DISABLED: return "TRADE_DISABLED";
      case TRADE_RETCODE_MARKET_CLOSED: return "MARKET_CLOSED";
      case TRADE_RETCODE_NO_MONEY: return "NO_MONEY";
      case TRADE_RETCODE_PRICE_CHANGED: return "PRICE_CHANGED";
      case TRADE_RETCODE_PRICE_OFF: return "PRICE_OFF";
      case TRADE_RETCODE_TOO_MANY_REQUESTS: return "TOO_MANY_REQUESTS";
      case TRADE_RETCODE_CONNECTION: return "CONNECTION";
     }
   return "UNRECOGNIZED";
  }

// Only this function can reach OrderSend. The mode and demo gates are repeated
// here so callers cannot bypass them by omitting higher-level checks.
void GGExecuteProtectedMarketRequest(const string symbol,
                                     const ulong magic,
                                     const GGStrategySignal &signal,
                                     const GGExecutionConfig &config,
                                     const GGExecutionSymbolRules &rules,
                                     const ENUM_ORDER_TYPE_FILLING filling,
                                     const MqlTick &tick,
                                     const GGRiskDecision &risk,
                                     const double target,
                                     GoldGuardRuntimeState &state,
                                     GGExecutionResult &out,
                                     GoldGuardLogger &logger)
  {
   if(config.mode == GG_EXECUTION_DISABLED)
     {
      out.reason = GG_EXECUTION_DISABLED_REASON;
      logger.Info("Signal approved but execution disabled; no OrderCheck or OrderSend");
      return;
     }
   if(config.mode != GG_EXECUTION_CHECK_ONLY &&
      config.mode != GG_EXECUTION_DEMO_LIVE)
     {
      out.reason = GG_EXECUTION_REJECT_INVALID_CONFIG;
      return;
     }
   if(config.mode == GG_EXECUTION_DEMO_LIVE &&
      AccountInfoInteger(ACCOUNT_TRADE_MODE) != ACCOUNT_TRADE_MODE_DEMO)
     {
      out.reason = GG_EXECUTION_REJECT_NOT_DEMO;
      return;
     }
   if(GGExecutionIdentityUsed(state, symbol, magic, signal.signalBarTime,
                              signal.direction))
     {
      out.reason = GG_EXECUTION_REJECT_DUPLICATE_SIGNAL;
      state.executionDuplicateRejected++;
      return;
     }
   // Lock both CHECK_ONLY and DEMO_LIVE attempts before any preflight.
   GGMarkExecutionAttempt(state, symbol, magic, signal);
   out.attempted = true;
   out.signalBarTime = signal.signalBarTime;
   out.orderType = signal.direction == GG_SIGNAL_LONG ?
                   ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   out.filling = filling;
   out.requestedVolume = risk.finalVolume;
   out.requestedSL = signal.stopLossPrice;
   out.requestedTP = target;
   out.referencePrice = signal.direction == GG_SIGNAL_LONG ? tick.ask : tick.bid;

   MqlTradeRequest request;
   ZeroMemory(request);
   request.action = TRADE_ACTION_DEAL;
   request.magic = magic;
   request.symbol = symbol;
   request.volume = risk.finalVolume; // final fresh RiskManager decision only
   request.type = out.orderType;
   request.type_filling = filling;
   request.type_time = ORDER_TIME_GTC;
   request.sl = signal.stopLossPrice; // unchanged Strategy stop
   request.tp = target;
   request.comment = "GG-v0.7";
   if(rules.executionMode == SYMBOL_TRADE_EXECUTION_REQUEST ||
      rules.executionMode == SYMBOL_TRADE_EXECUTION_INSTANT)
     {
      request.price = out.referencePrice;
      request.deviation = (ulong)config.maxDeviationPoints;
     }
   else
      request.price = 0.0; // MARKET / EXCHANGE

   double projected_margin = 0.0;
   ResetLastError();
   if(!OrderCalcMargin(request.type, symbol, request.volume,
                       out.referencePrice, projected_margin) ||
      !MathIsValidNumber(projected_margin) || projected_margin < 0.0)
     {
      out.reason = GG_EXECUTION_REJECT_ORDERCHECK_FAILED;
      logger.Warning("OrderCalcMargin failed; symbol=" + symbol +
                     "; volume=" + (string)request.volume +
                     "; error=" + IntegerToString(GetLastError()));
      return;
     }
   logger.Info("Execution margin preflight estimate: " + (string)projected_margin);
   out.projectedMargin = projected_margin;

   MqlTradeCheckResult check;
   ZeroMemory(check);
   state.orderChecks++;
   out.orderCheckCalled = true;
   ResetLastError();
   const bool check_called = OrderCheck(request, check);
   const int check_error = GetLastError();
   out.checkRetcode = check.retcode;
   out.brokerComment = check.comment;
   logger.Info("OrderCheck: retcode=" + (string)check.retcode +
               "; balance=" + (string)check.balance +
               "; equity=" + (string)check.equity +
               "; margin=" + (string)check.margin +
               "; free_margin=" + (string)check.margin_free +
               "; margin_level=" + (string)check.margin_level +
               "; comment=" + check.comment);
   if(!check_called)
     {
      state.orderCheckRejected++;
      out.reason = GG_EXECUTION_REJECT_ORDERCHECK_FAILED;
      logger.Warning("OrderCheck call failed; error=" + IntegerToString(check_error));
      return;
     }
   if(check.retcode != 0)
     {
      state.orderCheckRejected++;
      out.reason = GG_EXECUTION_REJECT_ORDERCHECK_RETCODE;
      return;
     }
   state.orderCheckPassed++;
   out.orderCheckPassed = true;
   if(config.mode == GG_EXECUTION_CHECK_ONLY)
     {
      out.reason = GG_EXECUTION_OK;
      logger.Info("===== EXECUTION CHECK PASSED =====");
      logger.Info("Direction: " + GGSignalText(signal.direction) +
                  "; Volume: " + (string)request.volume +
                  "; Reference Entry: " + (string)out.referencePrice +
                  "; Stop Loss: " + (string)request.sl +
                  "; Take Profit: " + (string)request.tp +
                  "; Filling Policy: " + EnumToString(filling));
      logger.Info("OrderCheck: PASS. ORDER NOT SENT. Execution Mode: CHECK_ONLY");
      return;
     }
   // Hard gate immediately before the one and only send call.
   ResetLastError();
   const long account_mode = AccountInfoInteger(ACCOUNT_TRADE_MODE);
   if(GetLastError() != 0 || account_mode != ACCOUNT_TRADE_MODE_DEMO)
     {
      out.reason = GG_EXECUTION_REJECT_NOT_DEMO;
      return;
     }
   if(!GGCurrentPermissionsValid())
     {
      out.reason = GG_EXECUTION_REJECT_ENVIRONMENT_NOT_READY;
      return;
     }
   if(!GGSignalAgeValid(signal.generatedAtServer, TimeCurrent(),
                        config.maxSignalAgeSeconds))
     {
      out.reason = GG_EXECUTION_REJECT_STALE_SIGNAL;
      state.executionStaleRejected++;
      return;
     }
   if(GGAnyOwnedPositionMissingStop(magic))
     {
      out.reason = GG_EXECUTION_REJECT_UNPROTECTED_POSITION;
      return;
     }
   MqlTradeResult server;
   ZeroMemory(server);
   state.orderSendAttempts++;
   out.orderSendCalled = true;
   ResetLastError();
   const bool send_called = OrderSend(request, server);
   out.orderSendReturned = send_called;
   const int send_error = GetLastError();
   out.serverRetcode = server.retcode;
   out.orderTicket = server.order;
   out.dealTicket = server.deal;
   out.requestId = server.request_id;
   out.filledPrice = server.price;
   out.filledVolume = server.volume;
   out.brokerComment = server.comment;
   if(!send_called)
     {
      out.reason = GG_EXECUTION_REJECT_ORDERSEND_FAILED;
      state.serverRejectedExecutions++;
      logger.Warning("OrderSend call failed; error=" + IntegerToString(send_error) +
                     "; retcode=" + (string)server.retcode +
                     "; comment=" + server.comment);
      return;
     }
   if(server.retcode == TRADE_RETCODE_DONE)
     {
      out.executed = true;
      out.reason = GG_EXECUTION_OK;
      state.ordersExecuted++;
      logger.Info("===== GOLDGUARD DEMO ORDER EXECUTED =====");
      logger.Info("Signal Bar: " +
                  TimeToString(signal.signalBarTime, TIME_DATE | TIME_MINUTES) +
                  "; Direction: " + GGSignalText(signal.direction));
      logger.Info("Requested/Filled Volume: " + (string)request.volume + "/" +
                  (string)server.volume + "; SL/TP: " +
                  (string)request.sl + "/" + (string)request.tp +
                  "; Fill Policy: " + EnumToString(filling));
      logger.Info("Deal/Order/Request ID: " + (string)server.deal + "/" +
                  (string)server.order + "/" + (string)server.request_id +
                  "; Filled Price: " + (string)server.price +
                  "; Server Retcode: " + (string)server.retcode +
                  "; Broker Comment: " + server.comment + "; DEMO ACCOUNT ONLY");
      return;
     }
   if(server.retcode == TRADE_RETCODE_DONE_PARTIAL)
     {
      out.partial = true;
      out.reason = GG_EXECUTION_REJECT_PARTIAL_FILL;
      state.partialFills++;
      logger.Warning("PARTIAL FILL. NO AUTOMATIC RETRY. GoldGuard demo fill: requested=" +
                     (string)request.volume + "; filled=" +
                     (string)server.volume + "; conceptual remainder=" +
                     (string)MathMax(0.0, request.volume - server.volume) +
                     "; deal=" +
                     (string)server.deal + "; no remainder will be sent");
      return;
     }
   if(server.retcode == TRADE_RETCODE_PLACED)
     {
      out.reason = GG_EXECUTION_ACCEPTED_UNCONFIRMED;
      logger.Warning("GoldGuard request accepted/placed but execution unconfirmed; order=" +
                     (string)server.order + "; no resend");
      return;
     }
   out.reason = GG_EXECUTION_REJECT_SERVER_REJECTED;
   state.serverRejectedExecutions++;
   logger.Warning("GoldGuard server rejected execution; retcode=" +
                  (string)server.retcode + " (" +
                  GGServerRetcodeText(server.retcode) + "); comment=" + server.comment +
                  "; no retry");
  }

#endif
