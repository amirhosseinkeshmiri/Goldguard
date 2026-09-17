#ifndef GOLDGUARD_POSITION_MANAGER_MQH
#define GOLDGUARD_POSITION_MANAGER_MQH

void GGWarnManagedPosition(GGManagedPosition &position, const string message,
                           GoldGuardLogger &logger)
  {
   const datetime now = TimeCurrent();
   if(position.lastWarningTime == 0 || now - position.lastWarningTime >= 60)
     {
      logger.Warning(message + "; ticket=" + (string)position.ticket +
                     "; symbol=" + position.symbol);
      position.lastWarningTime = now;
     }
  }

int GGFindManagedPosition(const GGManagedPosition &positions[],
                          const ulong identifier)
  {
   for(int i = 0; i < ArraySize(positions); i++)
      if(positions[i].identifier == identifier) return i;
   return -1;
  }

bool GGNewManagedCandidate(const GGManagedPosition &position,
                           const double candidate, const double tick_size)
  {
   return GGStopImproves(position.type, position.currentSL,
                         candidate, tick_size) &&
          (position.lastRequestedSL <= 0.0 ||
           GGStopImproves(position.type, position.lastRequestedSL,
                          candidate, tick_size));
  }

bool GGReadManagementSymbolRules(const string symbol, double &point,
                                 double &tick_size, long &stops,
                                 long &freeze)
  {
   long order_mode = 0;
   return SymbolInfoInteger(symbol, SYMBOL_ORDER_MODE, order_mode) &&
          (order_mode & SYMBOL_ORDER_SL) != 0 &&
          SymbolInfoDouble(symbol, SYMBOL_POINT, point) && point > 0.0 &&
          SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE, tick_size) &&
          tick_size > 0.0 &&
          SymbolInfoInteger(symbol, SYMBOL_TRADE_STOPS_LEVEL, stops) &&
          stops >= 0 &&
          SymbolInfoInteger(symbol, SYMBOL_TRADE_FREEZE_LEVEL, freeze) &&
          freeze >= 0;
  }

bool GGValidManagedStop(const GGManagedPosition &position,
                        const double candidate, const MqlTick &tick,
                        const double point, const double tick_size,
                        const long stops, const long freeze)
  {
   if(!MathIsValidNumber(position.currentSL) ||
      !MathIsValidNumber(position.currentTP) ||
      position.currentSL <= 0.0 || position.currentTP <= 0.0 ||
      !GGStopImproves(position.type, position.currentSL,
                      candidate, tick_size) ||
      !GGAlignedToTick(candidate, tick_size) ||
      !MathIsValidNumber(tick.bid) || !MathIsValidNumber(tick.ask) ||
      tick.bid <= 0.0 || tick.ask <= 0.0 || tick.ask < tick.bid ||
      tick.time <= 0 || tick.time_msc <= 0 ||
      TimeCurrent() < tick.time || TimeCurrent() - tick.time > 60) return false;
   const double required = (double)MathMax(stops, freeze) * point;
   const double freeze_distance = (double)freeze * point;
   if(position.type == POSITION_TYPE_BUY)
     {
      if(candidate >= tick.bid || candidate > tick.bid - required + 1e-9)
         return false;
      if(freeze > 0 &&
         (position.currentSL >= tick.bid - freeze_distance - 1e-9 ||
          position.currentTP <= tick.bid + freeze_distance + 1e-9))
         return false;
     }
   else if(position.type == POSITION_TYPE_SELL)
     {
      if(candidate <= tick.ask || candidate < tick.ask + required - 1e-9)
         return false;
      if(freeze > 0 &&
         (position.currentSL <= tick.ask + freeze_distance + 1e-9 ||
          position.currentTP >= tick.ask - freeze_distance - 1e-9))
         return false;
     }
   else return false;
   return true;
  }

bool GGCalculateTrailingStop(const GGManagedPosition &position,
                             const GGPositionManagerConfig &config,
                             const int atr_period,
                             const double tick_size,
                             double &candidate, double &atr,
                             double &swing)
  {
   const int count = MathMax(100,
      MathMax(config.trailingSwingLookbackBars, atr_period + 1));
   MqlRates bars[];
   int error = 0;
   if(!GGGetClosedBars(position.symbol, PERIOD_M15, count, bars, error) ||
      !GGStrategyATR(bars, count, atr_period, count - 1, atr)) return false;
   swing = position.type == POSITION_TYPE_BUY ? DBL_MAX : -DBL_MAX;
   for(int i = count - config.trailingSwingLookbackBars; i < count; i++)
     {
      if(position.type == POSITION_TYPE_BUY)
         swing = MathMin(swing, bars[i].low);
      else
         swing = MathMax(swing, bars[i].high);
     }
   const double raw = position.type == POSITION_TYPE_BUY ?
      swing - config.trailingBufferATR * atr :
      swing + config.trailingBufferATR * atr;
   candidate = GGAlignSaferStop(position.type, raw, tick_size);
   return candidate > 0.0;
  }

void GGAttemptManagedStop(GGManagedPosition &position,
                          const double proposed_sl, const bool from_trailing,
                          const ENUM_GG_EXECUTION_MODE mode,
                          const ulong magic, GoldGuardRuntimeState &state,
                          GoldGuardLogger &logger)
  {
   if(mode == GG_EXECUTION_DISABLED || !state.positionManagerReady) return;
   // Real and contest accounts are monitoring-only, even if the Phase 1
   // InpRequireDemoAccount preference was disabled.
   if(AccountInfoInteger(ACCOUNT_TRADE_MODE) != ACCOUNT_TRADE_MODE_DEMO) return;
   GGManagedPosition current = position;
   if(!GGReadManagedPosition(position.ticket, magic, current) ||
      current.identifier != position.identifier ||
      current.symbol != position.symbol ||
      current.currentTP != position.currentTP ||
      current.currentSL != position.currentSL) return;
   double point = 0.0, tick_size = 0.0;
   long stops = 0, freeze = 0;
   if(!GGReadManagementSymbolRules(position.symbol, point, tick_size,
                                   stops, freeze)) return;
   const double candidate = GGAlignSaferStop(position.type, proposed_sl,
                                              tick_size);
   if(position.lastRequestedSL > 0.0 &&
      MathAbs(candidate - position.lastRequestedSL) <= tick_size * 0.5)
      return;
   MqlTick tick;
   int error = 0;
   if(!GGGetCurrentTick(position.symbol, tick, error) ||
      !GGValidManagedStop(current, candidate, tick, point, tick_size,
                          stops, freeze))
     {
      GGWarnManagedPosition(position, "Managed SL candidate invalid or broker stop/freeze zone active",
                            logger);
      return;
     }
   if(!GGCurrentPermissionsValid()) return;
   MqlTradeRequest request;
   ZeroMemory(request);
   request.action = TRADE_ACTION_SLTP;
   request.symbol = current.symbol;
   request.position = current.ticket;
   request.sl = candidate;
   request.tp = current.currentTP; // preserve the authoritative current TP
   request.magic = magic;
   // Lock this exact desired SL before either broker call. A changed candidate
   // may be reconsidered on a later cycle; this one is never retried.
   position.lastRequestedSL = candidate;
   position.lastRequestedSource = from_trailing ? "TRAILING" : "BREAK_EVEN";
   position.lastModificationTime = TimeCurrent();
   MqlTradeCheckResult check;
   ZeroMemory(check);
   ResetLastError();
   const bool checked = OrderCheck(request, check);
   const int check_error = GetLastError();
   logger.Info("GoldGuard SLTP OrderCheck: ticket=" + (string)request.position +
               "; proposed SL=" + (string)request.sl +
               "; preserved TP=" + (string)request.tp +
               "; retcode=" + (string)check.retcode +
               "; comment=" + check.comment);
   if(!checked || check.retcode != 0)
     {
      state.positionModifyRejected++;
      logger.Warning("GoldGuard SLTP OrderCheck rejected; error=" +
                     IntegerToString(check_error) + "; no retry for this SL");
      return;
     }
   position.lastCheckedSL = candidate;
   if(mode == GG_EXECUTION_CHECK_ONLY)
     {
      state.managementCheckOnlyPassed++;
      logger.Info("GoldGuard SLTP check passed; ORDER NOT SENT; mode=CHECK_ONLY");
      return;
     }
   if(mode != GG_EXECUTION_DEMO_LIVE ||
      AccountInfoInteger(ACCOUNT_TRADE_MODE) != ACCOUNT_TRADE_MODE_DEMO ||
      !GGCurrentPermissionsValid()) return;
   // Recheck authoritative position and protection just before the one send.
   GGManagedPosition before_send = current;
   if(!GGReadManagedPosition(current.ticket, magic, before_send) ||
      before_send.identifier != current.identifier ||
      before_send.currentSL != current.currentSL ||
      before_send.currentTP != request.tp) return;
   double send_point = 0.0, send_tick_size = 0.0;
   long send_stops = 0, send_freeze = 0;
   MqlTick send_tick;
   error = 0;
   if(!GGReadManagementSymbolRules(current.symbol, send_point,
                                   send_tick_size, send_stops, send_freeze) ||
      !GGGetCurrentTick(current.symbol, send_tick, error) ||
      !GGValidManagedStop(before_send, request.sl, send_tick,
                          send_point, send_tick_size,
                          send_stops, send_freeze)) return;
   state.positionModifyAttempts++;
   MqlTradeResult server;
   ZeroMemory(server);
   ResetLastError();
   const bool sent = OrderSend(request, server);
   const int send_error = GetLastError();
   logger.Info("GoldGuard SLTP result: sent=" + (sent ? "YES" : "NO") +
               "; retcode=" + (string)server.retcode + " (" +
               GGServerRetcodeText(server.retcode) + ")" +
               "; request_id=" + (string)server.request_id +
               "; comment=" + server.comment);
   if(!sent || server.retcode != TRADE_RETCODE_DONE)
     {
      state.positionModifyRejected++;
      logger.Warning("GoldGuard SLTP modification unconfirmed/rejected; error=" +
                     IntegerToString(send_error) + "; no retry for this SL");
      return;
     }
   GGManagedPosition refreshed = position;
   if(!GGReadManagedPosition(position.ticket, magic, refreshed) ||
      refreshed.identifier != position.identifier ||
      refreshed.currentTP != request.tp ||
      !GGStopImproves(position.type, position.currentSL,
                      refreshed.currentSL, tick_size))
     {
      logger.Warning("GoldGuard SLTP server DONE but authoritative position update not yet confirmed; ticket=" +
                     (string)position.ticket);
      return;
     }
   position.currentSL = refreshed.currentSL;
   position.currentTP = refreshed.currentTP;
   position.lastConfirmedSL = refreshed.currentSL;
   state.positionModifySuccess++;
   if(from_trailing) state.trailingApplied++;
   else
     {
      state.breakEvenApplied++;
      position.breakEvenApplied = true;
     }
   logger.Info("GoldGuard safer SL confirmed: ticket=" + (string)position.ticket +
               "; SL=" + (string)position.currentSL +
               "; TP unchanged=" + (string)position.currentTP);
  }

void GGManageOnePosition(GGManagedPosition &position,
                         const GGPositionManagerConfig &config,
                         const ENUM_GG_EXECUTION_MODE mode,
                         const ulong magic, const int atr_period,
                         GoldGuardRuntimeState &state,
                         GoldGuardLogger &logger)
  {
   if(!MathIsValidNumber(position.currentSL) ||
      position.currentSL <= 0.0)
     {
      GGWarnManagedPosition(position, "CRITICAL: GOLDGUARD POSITION HAS NO SL", logger);
      return;
     }
   if(!position.initialStateRecovered)
     {
      GGWarnManagedPosition(position, "POSITION_INITIAL_RISK_UNAVAILABLE; monitoring only", logger);
      return;
     }
   MqlTick tick;
   int error = 0;
   if(!GGGetCurrentTick(position.symbol, tick, error) ||
      !GGExecutionTickValid(tick, TimeCurrent(), 60))
     {
      GGWarnManagedPosition(position, "Position current tick unavailable or invalid", logger);
      return;
     }
   const double current_r = GGPositionR(position.type,
      position.initialOpenPrice, position.initialRiskDistance,
      tick.bid, tick.ask);
   if(current_r == -DBL_MAX) return;
   double point = 0.0, tick_size = 0.0;
   long stops = 0, freeze = 0;
   if(!GGReadManagementSymbolRules(position.symbol, point, tick_size,
                                   stops, freeze)) return;
   double selected = 0.0;
   bool from_trailing = false;
   if(config.breakEvenEnabled && current_r >= config.breakEvenTriggerR)
     {
      const double raw = position.type == POSITION_TYPE_BUY ?
         position.initialOpenPrice +
         position.initialRiskDistance * config.breakEvenOffsetR :
         position.initialOpenPrice -
         position.initialRiskDistance * config.breakEvenOffsetR;
      const double be_stop = GGAlignSaferStop(position.type, raw, tick_size);
      if(GGNewManagedCandidate(position, be_stop, tick_size))
        {
         selected = be_stop;
         if(position.lastLoggedBreakEvenSL <= 0.0 ||
            MathAbs(be_stop - position.lastLoggedBreakEvenSL) > tick_size * 0.5)
           {
            position.lastLoggedBreakEvenSL = be_stop;
            state.breakEvenCandidates++;
            logger.Info("===== BREAK-EVEN CANDIDATE ===== ticket=" +
                        (string)position.ticket + "; R=" + (string)current_r +
                        "; current SL=" + (string)position.currentSL +
                        "; proposed SL=" + (string)be_stop +
                        "; mode=" + GGExecutionModeText(mode));
           }
        }
     }
   MqlRates latest_closed;
   error = 0;
   bool trailing_new_bar = false;
   if(config.trailingEnabled &&
      GGGetLatestClosedBar(position.symbol, PERIOD_M15, latest_closed, error))
     {
      if(position.lastClosedM15Time == 0)
         position.lastClosedM15Time = latest_closed.time;
      else if(latest_closed.time > position.lastClosedM15Time)
        {
         position.lastClosedM15Time = latest_closed.time;
         trailing_new_bar = true;
        }
     }
   if(trailing_new_bar && current_r >= config.trailingStartR)
     {
         double trail_stop = 0.0, atr = 0.0, swing = 0.0;
         if(GGCalculateTrailingStop(position, config, atr_period, tick_size,
                                    trail_stop, atr, swing) &&
            GGNewManagedCandidate(position, trail_stop, tick_size))
           {
            if(position.lastLoggedTrailingSL <= 0.0 ||
               MathAbs(trail_stop - position.lastLoggedTrailingSL) > tick_size * 0.5)
              {
               position.lastLoggedTrailingSL = trail_stop;
               state.trailingCandidates++;
               logger.Info("===== TRAILING STOP CANDIDATE ===== ticket=" +
                           (string)position.ticket + "; R=" + (string)current_r +
                           "; closed M15 ATR=" + (string)atr +
                           "; swing=" + (string)swing +
                           "; buffer ATR=" + (string)config.trailingBufferATR +
                           "; current SL=" + (string)position.currentSL +
                           "; proposed SL=" + (string)trail_stop);
              }
            if(selected == 0.0 ||
               (position.type == POSITION_TYPE_BUY && trail_stop > selected) ||
               (position.type == POSITION_TYPE_SELL && trail_stop < selected))
              {
               selected = trail_stop;
               from_trailing = true;
              }
           }
     }
   if(selected > 0.0)
      GGAttemptManagedStop(position, selected, from_trailing, mode, magic,
                           state, logger);
  }

void GGScanManagedPositions(GGManagedPosition &positions[],
                            const GGPositionManagerConfig &config,
                            const ulong magic,
                            GoldGuardRuntimeState &state,
                            GoldGuardLogger &logger)
  {
   for(int i = 0; i < ArraySize(positions); i++)
      positions[i].seenInScan = false;
   const int total = PositionsTotal();
   if(TerminalInfoInteger(TERMINAL_CONNECTED) == 0) return;
   bool complete_scan = true;
   for(int i = 0; i < total; i++)
     {
      const ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
        {
         complete_scan = false;
         continue;
        }
      GGManagedPosition snapshot;
      ZeroMemory(snapshot);
      if(!GGReadManagedPosition(ticket, magic, snapshot)) continue;
      int index = GGFindManagedPosition(positions, snapshot.identifier);
      if(index < 0)
        {
         index = ArraySize(positions);
         if(ArrayResize(positions, index + 1) != index + 1) continue;
         positions[index] = snapshot;
         positions[index].seenInScan = true;
         state.positionsDiscovered++;
         if(GGRecoverInitialPositionState(positions[index], magic, logger))
            state.positionsRecovered++;
         MqlRates closed;
         int error = 0;
         if(GGGetLatestClosedBar(snapshot.symbol, PERIOD_M15, closed, error))
            positions[index].lastClosedM15Time = closed.time;
         GGLogRecoveredPosition(positions[index], config, logger);
         if(!MathIsValidNumber(positions[index].currentSL) ||
            positions[index].currentSL <= 0.0)
            GGWarnManagedPosition(positions[index],
               "CRITICAL: GOLDGUARD POSITION HAS NO SL", logger);
        }
      else
        {
         positions[index].ticket = snapshot.ticket;
         positions[index].volume = snapshot.volume;
         positions[index].openPrice = snapshot.openPrice;
         positions[index].currentPrice = snapshot.currentPrice;
         positions[index].currentSL = snapshot.currentSL;
         positions[index].currentTP = snapshot.currentTP;
         positions[index].seenInScan = true;
         if(!MathIsValidNumber(positions[index].currentSL) ||
            positions[index].currentSL <= 0.0)
            GGWarnManagedPosition(positions[index],
               "CRITICAL: GOLDGUARD POSITION HAS NO SL", logger);
         double tick_size = 0.0;
         if(positions[index].initialStateRecovered &&
            SymbolInfoDouble(snapshot.symbol, SYMBOL_TRADE_TICK_SIZE,
                             tick_size) && tick_size > 0.0 &&
            MathAbs(snapshot.openPrice -
                    positions[index].initialOpenPrice) > tick_size * 0.5)
           {
            positions[index].initialStateRecovered = false;
            GGWarnManagedPosition(positions[index],
               "POSITION_INITIAL_RISK_UNAVAILABLE: live open price changed",
               logger);
           }
         if(!positions[index].initialStateRecovered &&
            (positions[index].lastRecoveryAttemptTime == 0 ||
             TimeCurrent() - positions[index].lastRecoveryAttemptTime >= 60) &&
            GGRecoverInitialPositionState(positions[index], magic, logger))
           {
            state.positionsRecovered++;
            GGLogRecoveredPosition(positions[index], config, logger);
           }
        }
     }
   if(!complete_scan) return;
   for(int i = ArraySize(positions) - 1; i >= 0; i--)
     {
      if(positions[i].seenInScan) continue;
      GGLogManagedPositionExit(positions[i], logger);
      state.positionsClosedObserved++;
      for(int j = i; j < ArraySize(positions) - 1; j++)
         positions[j] = positions[j + 1];
      ArrayResize(positions, ArraySize(positions) - 1);
     }
  }

void GGMonitorManagedPositions(GGManagedPosition &positions[],
                               const GGPositionManagerConfig &config,
                               const ENUM_GG_EXECUTION_MODE mode,
                               const ulong magic, const int atr_period,
                               GoldGuardRuntimeState &state,
                               GoldGuardLogger &logger)
  {
   GGScanManagedPositions(positions, config, magic, state, logger);
   if(!state.positionManagerReady) return;
   for(int i = 0; i < ArraySize(positions); i++)
      GGManageOnePosition(positions[i], config, mode, magic, atr_period,
                          state, logger);
  }

#endif
