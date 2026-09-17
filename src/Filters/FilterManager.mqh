#ifndef GOLDGUARD_FILTER_MANAGER_MQH
#define GOLDGUARD_FILTER_MANAGER_MQH

string GGFilterReasonText(const ENUM_GG_FILTER_REJECT_REASON reason)
  {
   switch(reason)
     {
      case GG_FILTER_OK: return "OK";
      case GG_FILTER_REJECT_INVALID_CONFIG: return "INVALID_CONFIG";
      case GG_FILTER_REJECT_ENVIRONMENT_NOT_READY: return "ENVIRONMENT_NOT_READY";
      case GG_FILTER_REJECT_MARKET_DATA_NOT_READY: return "MARKET_DATA_NOT_READY";
      case GG_FILTER_REJECT_INVALID_TICK: return "INVALID_TICK";
      case GG_FILTER_REJECT_SPREAD_DATA_UNAVAILABLE: return "SPREAD_DATA_UNAVAILABLE";
      case GG_FILTER_REJECT_SPREAD_TOO_HIGH: return "SPREAD_TOO_HIGH";
      case GG_FILTER_REJECT_SESSION_DATA_UNAVAILABLE: return "SESSION_DATA_UNAVAILABLE";
      case GG_FILTER_REJECT_MARKET_SESSION_CLOSED: return "MARKET_SESSION_CLOSED";
      case GG_FILTER_REJECT_VOLATILITY_DATA_UNAVAILABLE: return "VOLATILITY_DATA_UNAVAILABLE";
      case GG_FILTER_REJECT_VOLATILITY_TOO_HIGH: return "VOLATILITY_TOO_HIGH";
     }
   return "UNKNOWN_FILTER_REASON";
  }

bool GGValidFilterConfig(const GGFilterConfig &config)
  {
   if(config.spreadEnabled &&
      (config.spreadLookbackBars < 5 || config.spreadLookbackBars > 1000 ||
       config.minSpreadSamples < 5 ||
       config.minSpreadSamples > config.spreadLookbackBars ||
       !MathIsValidNumber(config.maxSpreadMedianMultiplier) ||
       config.maxSpreadMedianMultiplier <= 1.0 ||
       config.maxSpreadMedianMultiplier > 10.0 ||
       !MathIsValidNumber(config.maxSpreadPoints) ||
       config.maxSpreadPoints < 0.0)) return false;
   if(config.volatilityEnabled &&
      (config.volatilityLookbackBars < 5 ||
       config.volatilityLookbackBars > 1000 ||
       config.minVolatilitySamples < 5 ||
       config.minVolatilitySamples > config.volatilityLookbackBars ||
       !MathIsValidNumber(config.maxTrueRangeMedianMultiplier) ||
       config.maxTrueRangeMedianMultiplier <= 1.0 ||
       config.maxTrueRangeMedianMultiplier > 10.0)) return false;
   return true;
  }

void GGRefreshFilterBaselines(const string symbol, const GGFilterConfig &config,
                              const GGTimeframeState &m15,
                              GoldGuardRuntimeState &state,
                              GGFilterCache &cache)
  {
   if(!state.filterConfigValid || !state.marketDataReady || !m15.primed)
     {
      cache.spreadValid = false;
      cache.volatilityValid = false;
      state.filterEngineReady = false;
      return;
     }
   const datetime now = TimeCurrent();
   const bool new_closed_bar = cache.closedBarTime != m15.lastClosedBarTime;
   const bool retry_due = state.lastFilterBaselineAttemptTime == 0 ||
                          now - state.lastFilterBaselineAttemptTime >= 5;
   if(!new_closed_bar && !retry_due) return;
   if(!new_closed_bar &&
      (!config.spreadEnabled || cache.spreadValid) &&
      (!config.volatilityEnabled || cache.volatilityValid)) return;
   state.lastFilterBaselineAttemptTime = now;
   cache.closedBarTime = m15.lastClosedBarTime;
   if(config.spreadEnabled)
      GGRefreshSpreadBaseline(symbol, config, cache);
   if(config.volatilityEnabled)
      GGRefreshVolatilityBaseline(symbol, config, cache);
   state.filterEngineReady = state.filterConfigValid &&
      state.environmentReady && state.marketDataReady &&
      (!config.spreadEnabled || cache.spreadValid) &&
      (!config.volatilityEnabled || cache.volatilityValid);
  }

// The future Strategy calls this afresh immediately before requesting Risk.
bool GGEvaluateCurrentConditions(const string symbol,
                                 const GGFilterConfig &config,
                                 const GGFilterCache &cache,
                                 const GoldGuardRuntimeState &state,
                                 GGFilterDecision &decision)
  {
   ZeroMemory(decision);
   decision.reason = GG_FILTER_REJECT_INVALID_CONFIG;
   if(!state.filterConfigValid || !GGValidFilterConfig(config)) return false;
   if(!state.environmentReady)
     {
      decision.reason = GG_FILTER_REJECT_ENVIRONMENT_NOT_READY;
      return false;
     }
   if(!state.marketDataReady)
     {
      decision.reason = GG_FILTER_REJECT_MARKET_DATA_NOT_READY;
      return false;
     }
   if(config.sessionEnabled && !GGEvaluateSession(symbol, decision)) return false;
   if(!GGEvaluateSpread(symbol, config, cache, decision)) return false;
   if(!GGEvaluateVolatility(config, cache, decision)) return false;
   decision.reason = GG_FILTER_OK;
   decision.passed = true;
   return true;
  }

void GGLogFilterReport(const string symbol, const GGFilterConfig &config,
                       const GGFilterCache &cache,
                       const GoldGuardRuntimeState &state,
                       const GGFilterDecision &decision,
                       GoldGuardLogger &logger)
  {
   double live_spread = 0.0;
   const bool live_spread_valid = GGReadCurrentSpreadPoints(symbol, live_spread);
   const double ratio = cache.medianTrueRange > 0.0 ?
                        cache.latestTrueRange / cache.medianTrueRange : 0.0;
   logger.Info("===== GoldGuard Safety Filters =====");
   logger.Info("Spread Filter: " + (config.spreadEnabled ? "ENABLED" : "DISABLED / SKIPPED"));
   logger.Info("Spread Lookback: " + IntegerToString(config.spreadLookbackBars) +
               "; Valid Samples: " + IntegerToString(cache.spreadSamples));
   logger.Info("Current/Median Spread: " +
               (live_spread_valid ? (string)live_spread : "UNAVAILABLE") +
               "/" + (string)cache.medianSpreadPoints + " points");
   logger.Info("Spread Multiplier: " + (string)config.maxSpreadMedianMultiplier +
               "; Adaptive Limit: " +
               (string)(cache.medianSpreadPoints * config.maxSpreadMedianMultiplier));
   logger.Info("Absolute Spread Limit: " +
               (config.maxSpreadPoints > 0.0 ? (string)config.maxSpreadPoints : "DISABLED"));
   logger.Info("Session Filter: " + (config.sessionEnabled ? "ENABLED" : "DISABLED / SKIPPED") +
               "; Broker Session Open: " +
               (config.sessionEnabled ? (decision.brokerSessionOpen ? "YES" : "NO") : "SKIPPED"));
   logger.Info("Volatility Filter: " +
               (config.volatilityEnabled ? "ENABLED" : "DISABLED / SKIPPED"));
   logger.Info("Volatility Lookback: " + IntegerToString(config.volatilityLookbackBars) +
               "; Valid Samples: " + IntegerToString(cache.volatilitySamples));
   logger.Info("Latest/Median True Range: " + (string)cache.latestTrueRange +
               "/" + (string)cache.medianTrueRange +
               "; Ratio: " + (string)ratio +
               "; Max Ratio: " + (string)config.maxTrueRangeMedianMultiplier);
   logger.Info("Filter Engine Ready: " + (state.filterEngineReady ? "YES" : "NO"));
   logger.Info("Current Conditions: " + (decision.passed ? "PASS" : "REJECT") +
               "; Reason: " + GGFilterReasonText(decision.reason));
   logger.Info("Trading remains unimplemented.");
  }

void GGMonitorFilters(const string symbol, const GGFilterConfig &config,
                      GoldGuardRuntimeState &state, GGFilterCache &cache,
                      GoldGuardLogger &logger, const bool force = false)
  {
   const datetime now = TimeCurrent();
   if(!force && state.lastFilterEvaluationTime != 0 &&
      now - state.lastFilterEvaluationTime < 5) return;
   state.lastFilterEvaluationTime = now;
   state.filterEngineReady = state.filterConfigValid &&
      state.environmentReady && state.marketDataReady &&
      (!config.spreadEnabled || cache.spreadValid) &&
      (!config.volatilityEnabled || cache.volatilityValid);
   GGFilterDecision decision;
   GGEvaluateCurrentConditions(symbol, config, cache, state, decision);
   const bool changed = decision.reason != state.lastFilterReason ||
                        decision.passed != state.lastFilterPassed;
   if(force || changed || state.lastFilterLogTime == 0 ||
      now - state.lastFilterLogTime >= 300)
     {
      GGLogFilterReport(symbol, config, cache, state, decision, logger);
      state.lastFilterLogTime = now;
     }
   state.lastFilterPassed = decision.passed;
   state.lastFilterReason = decision.reason;
  }

void GGInitializeFilterManager(const string symbol, const GGFilterConfig &config,
                               const GGTimeframeState &m15,
                               GoldGuardRuntimeState &state,
                               GGFilterCache &cache,
                               GoldGuardLogger &logger)
  {
   ZeroMemory(cache);
   state.filterEngineChecked = true;
   state.filterConfigValid = GGValidFilterConfig(config) && GGSessionMathCheck();
   if(!state.filterConfigValid)
      logger.Error("Filter configuration or session math invalid; engine fails closed");
   else
     {
      if(!config.spreadEnabled) logger.Info("Spread Filter intentionally disabled / SKIPPED");
      if(!config.sessionEnabled) logger.Info("Session Filter intentionally disabled / SKIPPED");
      if(!config.volatilityEnabled) logger.Info("Volatility Filter intentionally disabled / SKIPPED");
      GGRefreshFilterBaselines(symbol, config, m15, state, cache);
     }
   GGMonitorFilters(symbol, config, state, cache, logger, true);
  }

void GGMaybeRunFilterDiagnostic(const bool enabled, const string symbol,
                                const GGFilterConfig &config,
                                GoldGuardRuntimeState &state,
                                const GGFilterCache &cache,
                                GoldGuardLogger &logger)
  {
   if(!enabled || state.filterDiagnosticPerformed || !state.filterEngineReady) return;
   state.filterDiagnosticPerformed = true;
   GGFilterDecision decision;
   GGEvaluateCurrentConditions(symbol, config, cache, state, decision);
   double live_spread = 0.0;
   const bool live_spread_valid = GGReadCurrentSpreadPoints(symbol, live_spread);
   const double ratio = cache.medianTrueRange > 0.0 ?
                        cache.latestTrueRange / cache.medianTrueRange : 0.0;
   logger.Debug("SYNTHETIC FILTER DIAGNOSTIC — NO TRADING SIGNAL — NO ORDER WILL BE SENT");
   logger.Debug("Current/Median/Adaptive/Absolute Spread: " +
                (live_spread_valid ? (string)live_spread : "UNAVAILABLE") + "/" +
                (string)cache.medianSpreadPoints + "/" +
                (string)(cache.medianSpreadPoints * config.maxSpreadMedianMultiplier) + "/" +
                (string)config.maxSpreadPoints);
   logger.Debug("Broker Session Open: " + (decision.brokerSessionOpen ? "YES" : "NO"));
   logger.Debug("Latest/Median True Range and Ratio: " +
                (string)cache.latestTrueRange + "/" +
                (string)cache.medianTrueRange + "/" +
                (string)ratio);
   logger.Debug("Decision: " + (decision.passed ? "PASS" : "REJECT") +
                "; Reason: " + GGFilterReasonText(decision.reason));
  }

#endif
