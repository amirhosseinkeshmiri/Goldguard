#ifndef GOLDGUARD_RISK_GUARDS_MQH
#define GOLDGUARD_RISK_GUARDS_MQH

string GGRiskReasonText(const ENUM_GG_RISK_REJECT_REASON reason)
  {
   switch(reason)
     {
      case GG_RISK_OK: return "OK";
      case GG_RISK_REJECT_INVALID_CONFIG: return "INVALID_CONFIG";
      case GG_RISK_REJECT_INVALID_EQUITY: return "INVALID_EQUITY";
      case GG_RISK_REJECT_ENVIRONMENT_NOT_READY: return "ENVIRONMENT_NOT_READY";
      case GG_RISK_REJECT_MARKET_DATA_NOT_READY: return "MARKET_DATA_NOT_READY";
      case GG_RISK_REJECT_HISTORY_UNAVAILABLE: return "HISTORY_UNAVAILABLE";
      case GG_RISK_REJECT_INVALID_SYMBOL: return "INVALID_SYMBOL";
      case GG_RISK_REJECT_INVALID_ORDER_TYPE: return "INVALID_ORDER_TYPE";
      case GG_RISK_REJECT_INVALID_ENTRY: return "INVALID_ENTRY";
      case GG_RISK_REJECT_INVALID_STOP: return "INVALID_STOP";
      case GG_RISK_REJECT_INVALID_STOP_DIRECTION: return "INVALID_STOP_DIRECTION";
      case GG_RISK_REJECT_STOP_TOO_CLOSE: return "STOP_TOO_CLOSE";
      case GG_RISK_REJECT_PRICE_ALIGNMENT: return "PRICE_ALIGNMENT";
      case GG_RISK_REJECT_PROFIT_CALC_FAILED: return "PROFIT_CALC_FAILED";
      case GG_RISK_REJECT_MIN_VOLUME_EXCEEDS_RISK: return "MIN_VOLUME_EXCEEDS_RISK";
      case GG_RISK_REJECT_INVALID_VOLUME: return "INVALID_VOLUME";
      case GG_RISK_REJECT_DAILY_LOSS_LIMIT: return "DAILY_LOSS_LIMIT";
      case GG_RISK_REJECT_WEEKLY_LOSS_LIMIT: return "WEEKLY_LOSS_LIMIT";
      case GG_RISK_REJECT_DRAWDOWN_LIMIT: return "DRAWDOWN_LIMIT";
      case GG_RISK_REJECT_CONSECUTIVE_LOSS_LIMIT: return "CONSECUTIVE_LOSS_LIMIT";
      case GG_RISK_REJECT_MAX_TRADES_PER_DAY: return "MAX_TRADES_PER_DAY";
      case GG_RISK_REJECT_MAX_OPEN_POSITIONS: return "MAX_OPEN_POSITIONS";
     }
   return "UNKNOWN_RISK_REASON";
  }

bool GGValidRiskConfig(const GGRiskConfig &config)
  {
   return MathIsValidNumber(config.riskPercent) &&
          MathIsValidNumber(config.dailyLossPercent) &&
          MathIsValidNumber(config.weeklyLossPercent) &&
          MathIsValidNumber(config.drawdownPercent) &&
          config.riskPercent > 0.0 && config.riskPercent <= 1.0 &&
          config.dailyLossPercent > 0.0 && config.dailyLossPercent <= 3.0 &&
          config.weeklyLossPercent > 0.0 && config.weeklyLossPercent <= 7.5 &&
          config.drawdownPercent > 0.0 && config.drawdownPercent <= 15.0 &&
          config.riskPercent <= config.dailyLossPercent &&
          config.dailyLossPercent <= config.weeklyLossPercent &&
          config.weeklyLossPercent <= config.drawdownPercent &&
          config.maxConsecutiveLosses >= 1 && config.maxConsecutiveLosses <= 10 &&
          config.maxTradesPerDay >= 1 && config.maxTradesPerDay <= 20 &&
          config.maxOpenPositions >= 1 && config.maxOpenPositions <= 5;
  }

bool GGDailyLossExceeded(const double daily_net, const double limit_money)
  {
   return daily_net <= -limit_money;
  }

bool GGWeeklyLossExceeded(const double weekly_net, const double limit_money)
  {
   return weekly_net <= -limit_money;
  }

bool GGDrawdownExceeded(const double drawdown_percent, const double limit_percent)
  {
   return drawdown_percent >= limit_percent;
  }

bool GGConsecutiveLossLimitExceeded(const int count, const int limit)
  {
   return count >= limit;
  }

bool GGMaxTradesExceeded(const int count, const int limit)
  {
   return count >= limit;
  }

bool GGMaxOpenPositionsExceeded(const int count, const int limit)
  {
   return count >= limit;
  }

// Pure guard checks; safe to run in a demo terminal or Strategy Tester.
bool GGCheckRiskGuardMath()
  {
   return GGDailyLossExceeded(-100.0, 100.0) &&
          GGWeeklyLossExceeded(-250.0, 250.0) &&
          GGDrawdownExceeded(5.0, 5.0) &&
          GGConsecutiveLossLimitExceeded(2, 2) &&
          GGMaxTradesExceeded(3, 3) &&
          GGMaxOpenPositionsExceeded(1, 1) &&
          !GGDailyLossExceeded(-99.0, 100.0);
  }

#endif
