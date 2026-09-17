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

#endif
