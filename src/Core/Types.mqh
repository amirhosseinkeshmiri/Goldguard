#ifndef GOLDGUARD_TYPES_MQH
#define GOLDGUARD_TYPES_MQH

enum ENUM_GOLDGUARD_LOG_LEVEL
  {
   GOLDGUARD_LOG_DEBUG,
   GOLDGUARD_LOG_INFO,
   GOLDGUARD_LOG_WARNING,
   GOLDGUARD_LOG_ERROR
  };

struct GGSymbolSnapshot
  {
   string symbol;
   int digits;
   double point;
   double volumeMin;
   double volumeMax;
   double volumeStep;
   double volumeLimit;
   double tickSize;
   double tickValue;
   double tickValueProfit;
   double tickValueLoss;
   double contractSize;
   int stopsLevelPoints;
   int freezeLevelPoints;
   ENUM_SYMBOL_TRADE_MODE tradeMode;
   ENUM_SYMBOL_TRADE_EXECUTION executionMode;
   ENUM_SYMBOL_CALC_MODE calculationMode;
   long fillingMode;
   long orderMode;
  };

struct GGAccountSnapshot
  {
   double balance;
   double equity;
   double margin;
   double freeMargin;
   string currency;
   long leverage;
   ENUM_ACCOUNT_TRADE_MODE tradeMode;
   ENUM_ACCOUNT_MARGIN_MODE marginMode;
   bool tradeAllowed;
   bool expertTradingAllowed;
   bool fifoClose;
   bool hedgeAllowed;
  };

struct GGPermissionSnapshot
  {
   bool terminalConnected;
   bool terminalTradingAllowed;
   bool programTradingAllowed;
  };

struct GGTimeframeState
  {
   ENUM_TIMEFRAMES timeframe;
   bool synchronized;
   bool historyReady;
   bool primed;
   long barsAvailable;
   datetime currentBarOpenTime;
   datetime previousBarOpenTime;
   datetime lastClosedBarTime;
   datetime lastWarningTime;
   ulong newBarEvents;
  };

enum ENUM_GG_RISK_REJECT_REASON
  {
   GG_RISK_OK,
   GG_RISK_REJECT_INVALID_CONFIG,
   GG_RISK_REJECT_INVALID_EQUITY,
   GG_RISK_REJECT_ENVIRONMENT_NOT_READY,
   GG_RISK_REJECT_MARKET_DATA_NOT_READY,
   GG_RISK_REJECT_HISTORY_UNAVAILABLE,
   GG_RISK_REJECT_INVALID_SYMBOL,
   GG_RISK_REJECT_INVALID_ORDER_TYPE,
   GG_RISK_REJECT_INVALID_ENTRY,
   GG_RISK_REJECT_INVALID_STOP,
   GG_RISK_REJECT_INVALID_STOP_DIRECTION,
   GG_RISK_REJECT_STOP_TOO_CLOSE,
   GG_RISK_REJECT_PRICE_ALIGNMENT,
   GG_RISK_REJECT_PROFIT_CALC_FAILED,
   GG_RISK_REJECT_MIN_VOLUME_EXCEEDS_RISK,
   GG_RISK_REJECT_INVALID_VOLUME,
   GG_RISK_REJECT_DAILY_LOSS_LIMIT,
   GG_RISK_REJECT_WEEKLY_LOSS_LIMIT,
   GG_RISK_REJECT_DRAWDOWN_LIMIT,
   GG_RISK_REJECT_CONSECUTIVE_LOSS_LIMIT,
   GG_RISK_REJECT_MAX_TRADES_PER_DAY,
   GG_RISK_REJECT_MAX_OPEN_POSITIONS
  };

struct GGRiskCandidate
  {
   string symbol;
   ENUM_ORDER_TYPE orderType;
   double entryPrice;
   double stopLossPrice;
  };

struct GGRiskConfig
  {
   double riskPercent;
   double dailyLossPercent;
   double weeklyLossPercent;
   double drawdownPercent;
   int maxConsecutiveLosses;
   int maxTradesPerDay;
   int maxOpenPositions;
  };

struct GGRiskHistorySnapshot
  {
   bool valid;
   datetime dayStart;
   datetime weekStart;
   double dailyNetPnl;
   double weeklyNetPnl;
   int consecutiveLosses;
   int tradesToday;
   int openGoldGuardPositions;
   int error;
  };

struct GGRiskSnapshot
  {
   double balance;
   double equity;
   double riskBase;
   double runtimePeakEquity;
   double drawdownPercent;
   double dailyNetPnl;
   double weeklyNetPnl;
   double dailyLossLimit;
   double weeklyLossLimit;
   int tradesToday;
   int consecutiveLosses;
   int openGoldGuardPositions;
   bool historyValid;
  };

struct GGRiskDecision
  {
   bool approved;
   ENUM_GG_RISK_REJECT_REASON reason;
   double accountEquity;
   double allowedRiskMoney;
   double effectiveRiskMoney;
   double rawVolume;
   double finalVolume;
   double brokerVolumeMin;
   double brokerVolumeMax;
   double brokerVolumeStep;
   double estimatedLossMoney;
   double estimatedRiskPercent;
   double dailyNetPnl;
   double weeklyNetPnl;
   double currentDrawdownPercent;
   int consecutiveLosses;
   int tradesToday;
   int openGoldGuardPositions;
  };

enum ENUM_GG_FILTER_REJECT_REASON
  {
   GG_FILTER_OK,
   GG_FILTER_REJECT_INVALID_CONFIG,
   GG_FILTER_REJECT_ENVIRONMENT_NOT_READY,
   GG_FILTER_REJECT_MARKET_DATA_NOT_READY,
   GG_FILTER_REJECT_INVALID_TICK,
   GG_FILTER_REJECT_SPREAD_DATA_UNAVAILABLE,
   GG_FILTER_REJECT_SPREAD_TOO_HIGH,
   GG_FILTER_REJECT_SESSION_DATA_UNAVAILABLE,
   GG_FILTER_REJECT_MARKET_SESSION_CLOSED,
   GG_FILTER_REJECT_VOLATILITY_DATA_UNAVAILABLE,
   GG_FILTER_REJECT_VOLATILITY_TOO_HIGH
  };

struct GGFilterConfig
  {
   bool spreadEnabled;
   int spreadLookbackBars;
   int minSpreadSamples;
   double maxSpreadMedianMultiplier;
   double maxSpreadPoints;
   bool sessionEnabled;
   bool volatilityEnabled;
   int volatilityLookbackBars;
   int minVolatilitySamples;
   double maxTrueRangeMedianMultiplier;
  };

struct GGFilterCache
  {
   bool spreadValid;
   bool volatilityValid;
   datetime closedBarTime;
   int spreadSamples;
   int volatilitySamples;
   double medianSpreadPoints;
   double medianTrueRange;
   double latestTrueRange;
  };

struct GGFilterDecision
  {
   bool passed;
   ENUM_GG_FILTER_REJECT_REASON reason;
   double currentSpreadPoints;
   double medianSpreadPoints;
   double adaptiveSpreadLimitPoints;
   double absoluteSpreadLimitPoints;
   bool brokerSessionOpen;
   double latestTrueRange;
   double medianTrueRange;
   double volatilityRatio;
  };

#endif
