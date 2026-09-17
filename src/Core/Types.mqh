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

enum ENUM_GG_TREND_DIRECTION
  {
   GG_TREND_NONE,
   GG_TREND_BULLISH,
   GG_TREND_BEARISH
  };

enum ENUM_GG_SIGNAL_DIRECTION
  {
   GG_SIGNAL_NONE,
   GG_SIGNAL_LONG,
   GG_SIGNAL_SHORT
  };

enum ENUM_GG_STRATEGY_REASON
  {
   GG_STRATEGY_OK,
   GG_STRATEGY_DISABLED,
   GG_STRATEGY_INVALID_CONFIG,
   GG_STRATEGY_INSUFFICIENT_HISTORY,
   GG_STRATEGY_DATA_NOT_READY,
   GG_STRATEGY_NO_H1_TREND,
   GG_STRATEGY_NO_PULLBACK_TOUCH,
   GG_STRATEGY_PULLBACK_TOO_DEEP,
   GG_STRATEGY_CONFIRMATION_DIRECTION_FAILED,
   GG_STRATEGY_CONFIRMATION_EMA_FAILED,
   GG_STRATEGY_CONFIRMATION_BREAK_FAILED,
   GG_STRATEGY_CONFIRMATION_BODY_WEAK,
   GG_STRATEGY_STOP_INVALID,
   GG_STRATEGY_STOP_TOO_CLOSE,
   GG_STRATEGY_SIGNAL_LONG,
   GG_STRATEGY_SIGNAL_SHORT
  };

struct GGStrategyConfig
  {
   bool enabled;
   int h1FastEmaPeriod;
   int h1SlowEmaPeriod;
   int h1AtrPeriod;
   double minTrendSeparationATR;
   int m15PullbackEmaPeriod;
   int m15AtrPeriod;
   double maxPullbackDepthATR;
   double minConfirmationBodyRatio;
   int swingLookbackBars;
   double stopBufferATR;
   double initialRiskReward;
  };

struct GGTrendResult
  {
   ENUM_GG_TREND_DIRECTION direction;
   double h1Close;
   double fastEma;
   double previousFastEma;
   double slowEma;
   double atr;
   double separation;
   double separationATR;
  };

struct GGPullbackResult
  {
   bool valid;
   ENUM_GG_SIGNAL_DIRECTION direction;
   datetime pullbackBarTime;
   datetime confirmationBarTime;
   double pullbackEma;
   double confirmationEma;
   double pullbackAtr;
   double confirmationAtr;
   double pullbackDepth;
   double confirmationBodyRatio;
   bool touchPassed;
   bool depthPassed;
   bool directionPassed;
   bool emaPassed;
   bool breakPassed;
   bool bodyPassed;
  };

struct GGStrategySignal
  {
   ENUM_GG_SIGNAL_DIRECTION direction;
   datetime signalBarTime;
   datetime generatedAtServer;
   double stopLossPrice;
   double swingPrice;
   double stopDistanceFromClose;
   double stopDistanceATR;
   double suggestedRiskReward;
   ENUM_GG_TREND_DIRECTION h1Trend;
   double h1FastEma;
   double h1SlowEma;
   double h1Atr;
   double m15Ema;
   double m15Atr;
   double confirmationBodyRatio;
  };

enum ENUM_GG_EXECUTION_MODE
  {
   GG_EXECUTION_DISABLED = 0,
   GG_EXECUTION_CHECK_ONLY,
   GG_EXECUTION_DEMO_LIVE
  };

enum ENUM_GG_EXECUTION_REASON
  {
   GG_EXECUTION_OK,
   GG_EXECUTION_DISABLED_REASON,
   GG_EXECUTION_REJECT_INVALID_CONFIG,
   GG_EXECUTION_REJECT_NOT_DEMO,
   GG_EXECUTION_REJECT_ENVIRONMENT_NOT_READY,
   GG_EXECUTION_REJECT_MARKET_DATA_NOT_READY,
   GG_EXECUTION_REJECT_FILTER_ENGINE_NOT_READY,
   GG_EXECUTION_REJECT_RISK_ENGINE_NOT_READY,
   GG_EXECUTION_REJECT_STRATEGY_ENGINE_NOT_READY,
   GG_EXECUTION_REJECT_STALE_SIGNAL,
   GG_EXECUTION_REJECT_DUPLICATE_SIGNAL,
   GG_EXECUTION_REJECT_INVALID_DIRECTION,
   GG_EXECUTION_REJECT_INVALID_VOLUME,
   GG_EXECUTION_REJECT_INVALID_STOP,
   GG_EXECUTION_REJECT_INVALID_TARGET,
   GG_EXECUTION_REJECT_MARKET_ORDERS_NOT_ALLOWED,
   GG_EXECUTION_REJECT_DIRECTION_NOT_ALLOWED,
   GG_EXECUTION_REJECT_INVALID_TICK,
   GG_EXECUTION_REJECT_FILTERS_CHANGED,
   GG_EXECUTION_REJECT_RISK_CHANGED,
   GG_EXECUTION_REJECT_UNPROTECTED_POSITION,
   GG_EXECUTION_REJECT_FILL_POLICY_UNAVAILABLE,
   GG_EXECUTION_REJECT_ORDERCHECK_FAILED,
   GG_EXECUTION_REJECT_ORDERCHECK_RETCODE,
   GG_EXECUTION_REJECT_ORDERSEND_FAILED,
   GG_EXECUTION_REJECT_SERVER_REJECTED,
   GG_EXECUTION_REJECT_PARTIAL_FILL,
   GG_EXECUTION_ACCEPTED_UNCONFIRMED
  };

struct GGExecutionConfig
  {
   ENUM_GG_EXECUTION_MODE mode;
   int maxSignalAgeSeconds;
   int maxDeviationPoints;
  };

struct GGExecutionSymbolRules
  {
   long orderMode;
   long tradeMode;
   long executionMode;
   long fillingMode;
   long stopsLevel;
   long freezeLevel;
   double point;
   double tickSize;
   double volumeMin;
   double volumeMax;
   double volumeStep;
  };

struct GGExecutionResult
  {
   bool attempted;
   bool orderCheckCalled;
   bool orderCheckPassed;
   bool orderSendCalled;
   bool orderSendReturned;
   bool executed;
   bool partial;
   ENUM_GG_EXECUTION_REASON reason;
   datetime signalBarTime;
   ENUM_ORDER_TYPE orderType;
   ENUM_ORDER_TYPE_FILLING filling;
   double requestedVolume;
   double requestedSL;
   double requestedTP;
   double referencePrice;
   double filledPrice;
   double filledVolume;
   double projectedMargin;
   uint checkRetcode;
   uint serverRetcode;
   ulong orderTicket;
   ulong dealTicket;
   uint requestId;
   string brokerComment;
  };

struct GGPositionManagerConfig
  {
   bool breakEvenEnabled;
   double breakEvenTriggerR;
   double breakEvenOffsetR;
   bool trailingEnabled;
   double trailingStartR;
   int trailingSwingLookbackBars;
   double trailingBufferATR;
   int monitorSeconds;
  };

struct GGManagedPosition
  {
   ulong ticket;
   ulong identifier;
   string symbol;
   ENUM_POSITION_TYPE type;
   long magic;
   datetime openTime;
   double volume;
   double openPrice;
   double currentPrice;
   double currentSL;
   double currentTP;
   double initialOpenPrice;
   double initialSL;
   double initialTP;
   double initialRiskDistance;
   bool initialStateRecovered;
   bool breakEvenApplied;
   double lastRequestedSL;
   double lastLoggedBreakEvenSL;
   double lastLoggedTrailingSL;
   string lastRequestedSource;
   double lastCheckedSL;
   double lastConfirmedSL;
   datetime lastModificationTime;
   datetime lastClosedM15Time;
   bool seenInScan;
   datetime lastWarningTime;
   datetime lastRecoveryAttemptTime;
  };

struct GGStrategyEvaluation
  {
   bool signalFound;
   ENUM_GG_STRATEGY_REASON reason;
   GGTrendResult trend;
   GGPullbackResult pullback;
   GGStrategySignal signal;
  };

#endif
