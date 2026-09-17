#ifndef GOLDGUARD_JOURNAL_MQH
#define GOLDGUARD_JOURNAL_MQH

enum ENUM_GG_JOURNAL_MODE
  {
   GG_JOURNAL_DISABLED = 0,
   GG_JOURNAL_SIGNALS_AND_TRADES,
   GG_JOURNAL_FULL_RESEARCH
  };

enum ENUM_GG_JOURNAL_EVENT
  {
   GG_EVENT_SESSION_START,
   GG_EVENT_SESSION_STOP,
   GG_EVENT_STRATEGY_EVALUATION,
   GG_EVENT_SIGNAL_LONG,
   GG_EVENT_SIGNAL_SHORT,
   GG_EVENT_FILTER_CHECK,
   GG_EVENT_FILTER_REJECTION,
   GG_EVENT_RISK_REJECTION,
   GG_EVENT_RISK_APPROVAL,
   GG_EVENT_EXECUTION_CHECK,
   GG_EVENT_EXECUTION_RESULT,
   GG_EVENT_POSITION_OPENED,
   GG_EVENT_POSITION_RECOVERED,
   GG_EVENT_SL_MODIFICATION,
   GG_EVENT_POSITION_CLOSED
  };

string GGJournalModeText(const ENUM_GG_JOURNAL_MODE mode)
  {
   if(mode == GG_JOURNAL_DISABLED) return "DISABLED";
   if(mode == GG_JOURNAL_SIGNALS_AND_TRADES) return "SIGNALS_AND_TRADES";
   if(mode == GG_JOURNAL_FULL_RESEARCH) return "FULL_RESEARCH";
   return "INVALID";
  }

string GGJournalEventText(const ENUM_GG_JOURNAL_EVENT event_type)
  {
   switch(event_type)
     {
      case GG_EVENT_SESSION_START: return "SESSION_START";
      case GG_EVENT_SESSION_STOP: return "SESSION_STOP";
      case GG_EVENT_STRATEGY_EVALUATION: return "STRATEGY_EVALUATION";
      case GG_EVENT_SIGNAL_LONG: return "SIGNAL_LONG";
      case GG_EVENT_SIGNAL_SHORT: return "SIGNAL_SHORT";
      case GG_EVENT_FILTER_CHECK: return "FILTER_CHECK";
      case GG_EVENT_FILTER_REJECTION: return "FILTER_REJECTION";
      case GG_EVENT_RISK_REJECTION: return "RISK_REJECTION";
      case GG_EVENT_RISK_APPROVAL: return "RISK_APPROVAL";
      case GG_EVENT_EXECUTION_CHECK: return "EXECUTION_CHECK";
      case GG_EVENT_EXECUTION_RESULT: return "EXECUTION_RESULT";
      case GG_EVENT_POSITION_OPENED: return "POSITION_OPENED";
      case GG_EVENT_POSITION_RECOVERED: return "POSITION_RECOVERED";
      case GG_EVENT_SL_MODIFICATION: return "SL_MODIFICATION";
      case GG_EVENT_POSITION_CLOSED: return "POSITION_CLOSED";
     }
   return "UNKNOWN";
  }

struct GGAnalyticsConfig
  {
   bool enabled;
   ENUM_GG_JOURNAL_MODE journalMode;
   int flushSeconds;
   bool journalInTester;
   bool journalInOptimization;
   int historyDays;
  };

struct GGJournalSession
  {
   string id;
   int eventsHandle;
   int tradesHandle;
   bool writesAllowed;
   bool eventHealthy;
   bool tradeHealthy;
   datetime lastFlushTime;
  };

struct GGJournalRow
  {
   ENUM_GG_JOURNAL_EVENT eventType;
   datetime serverTime;
   string symbol;
   string timeframe;
   datetime signalBarTime;
   string direction;
   string strategyReason;
   string h1Trend;
   string entryReference;
   string stopLoss;
   string target;
   string filterPass;
   string filterReason;
   string riskApproved;
   string riskReason;
   string riskVolume;
   string allowedRiskMoney;
   string estimatedLossMoney;
   string estimatedRiskPercent;
   string executionMode;
   string orderCheckRetcode;
   string serverRetcode;
   string orderTicket;
   string dealTicket;
   string positionTicket;
   string positionIdentifier;
   string netPnl;
   string rMultiple;
   string note;
  };

string GGJournalNumber(const double value, const int digits=8)
  {
   if(!MathIsValidNumber(value)) return "";
   return DoubleToString(value, digits);
  }

string GGJournalTime(const datetime value)
  {
   if(value <= 0) return "";
   return TimeToString(value, TIME_DATE | TIME_SECONDS);
  }

string GGJournalSafeText(string value)
  {
   StringReplace(value, ";", " ");
   StringReplace(value, "\r", " ");
   StringReplace(value, "\n", " ");
   StringReplace(value, "\t", " ");
   StringReplace(value, "\"", "'");
   for(int i = 0; i < StringLen(value); i++)
      if(StringGetCharacter(value, i) < 32)
         StringSetCharacter(value, i, 32);
   return value;
  }

string GGJournalSafeFilename(const string value)
  {
   string safe = "";
   for(int i = 0; i < StringLen(value); i++)
     {
      const ushort ch = StringGetCharacter(value, i);
      if((ch >= 'A' && ch <= 'Z') || (ch >= 'a' && ch <= 'z') ||
         (ch >= '0' && ch <= '9') || ch == '_' || ch == '-')
         safe += ShortToString(ch);
      else safe += "_";
     }
   return safe == "" ? "SYMBOL" : safe;
  }

bool GGValidAnalyticsConfig(const GGAnalyticsConfig &config)
  {
   return config.journalMode >= GG_JOURNAL_DISABLED &&
          config.journalMode <= GG_JOURNAL_FULL_RESEARCH &&
          config.flushSeconds >= 1 && config.flushSeconds <= 300 &&
          config.historyDays >= 0 && config.historyDays <= 36500;
  }

bool GGJournalWriteEventHeader(const int handle)
  {
   return FileWrite(handle, "schema_version", "session_id", "server_time", "event_type",
      "symbol", "timeframe", "signal_bar_time", "direction", "strategy_reason",
      "h1_trend", "entry_reference", "stop_loss", "target", "filter_pass",
      "filter_reason", "risk_approved", "risk_reason", "risk_volume",
      "allowed_risk_money", "estimated_loss_money", "estimated_risk_percent",
      "execution_mode", "order_check_retcode", "server_retcode", "order_ticket",
      "deal_ticket", "position_ticket", "position_identifier", "net_pnl",
      "r_multiple", "note") > 0;
  }

bool GGJournalWriteTradeHeader(const int handle)
  {
   return FileWrite(handle, "schema_version", "session_id", "position_identifier",
      "symbol", "direction", "open_time", "close_time", "initial_volume",
      "closed_volume", "average_entry_price", "average_exit_price",
      "initial_sl", "initial_tp", "initial_risk_money", "gross_profit",
      "commission", "swap", "fee", "net_result", "result_class",
      "exit_reason", "r_multiple", "r_available", "complete") > 0;
  }

bool GGJournalOpen(GGJournalSession &session, const GGAnalyticsConfig &config,
                   const string symbol, const ulong magic,
                   const ENUM_GG_EXECUTION_MODE execution_mode,
                   GoldGuardRuntimeState &state, GoldGuardLogger &logger)
  {
   session.eventsHandle = INVALID_HANDLE;
   session.tradesHandle = INVALID_HANDLE;
   session.writesAllowed = config.enabled &&
      config.journalMode != GG_JOURNAL_DISABLED &&
      (!MQLInfoInteger(MQL_TESTER) || config.journalInTester) &&
      (!MQLInfoInteger(MQL_OPTIMIZATION) || config.journalInOptimization);
   session.eventHealthy = false;
   session.tradeHealthy = false;
   session.lastFlushTime = TimeCurrent();
   MqlDateTime clock;
   ZeroMemory(clock);
   TimeToStruct(TimeCurrent(), clock);
   const string stamp = StringFormat("%04d%02d%02d_%02d%02d%02d",
      clock.year, clock.mon, clock.day, clock.hour, clock.min, clock.sec);
   const string base = stamp + "_" + GGJournalSafeFilename(symbol) + "_" +
      (string)magic + "_" + GGExecutionModeText(execution_mode) + "_" +
      (string)GetTickCount();
   session.id = base;
   if(!session.writesAllowed) return true;
   const string directory = "GoldGuard\\journal\\";
   bool unique_name = false;
   for(int suffix = 0; suffix < 1000; suffix++)
     {
      session.id = suffix == 0 ? base : base + "_" + IntegerToString(suffix);
      if(!FileIsExist(directory + session.id + "_events.csv") &&
         !FileIsExist(directory + session.id + "_trades.csv"))
        {
         unique_name = true;
         break;
        }
     }
   if(!unique_name)
     {
      state.journalWriteFailures++;
      logger.Warning("Analytics journal unavailable: unique session filename exhausted");
      return false;
     }
   const int flags = FILE_READ | FILE_WRITE | FILE_CSV |
                     FILE_ANSI | FILE_SHARE_READ;
   ResetLastError();
   session.eventsHandle = FileOpen(directory + session.id + "_events.csv",
                                   flags, ';', CP_UTF8);
   if(session.eventsHandle == INVALID_HANDLE)
     {
      state.journalWriteFailures++;
      logger.Warning("Analytics event journal unavailable; error=" +
                     IntegerToString(GetLastError()));
     }
   else
     {
      session.eventHealthy = true;
      if(FileSize(session.eventsHandle) == 0)
         session.eventHealthy = GGJournalWriteEventHeader(session.eventsHandle);
      if(session.eventHealthy)
         session.eventHealthy = FileSeek(session.eventsHandle, 0, SEEK_END);
      if(!session.eventHealthy)
        {
         state.journalWriteFailures++;
         logger.Warning("Analytics event journal header/seek failed; error=" +
                        IntegerToString(GetLastError()));
        }
     }
   ResetLastError();
   session.tradesHandle = FileOpen(directory + session.id + "_trades.csv",
                                   flags, ';', CP_UTF8);
   if(session.tradesHandle == INVALID_HANDLE)
     {
      state.journalWriteFailures++;
      logger.Warning("Analytics trade journal unavailable; error=" +
                     IntegerToString(GetLastError()));
     }
   else
     {
      session.tradeHealthy = true;
      if(FileSize(session.tradesHandle) == 0)
         session.tradeHealthy = GGJournalWriteTradeHeader(session.tradesHandle);
      if(session.tradeHealthy)
         session.tradeHealthy = FileSeek(session.tradesHandle, 0, SEEK_END);
      if(!session.tradeHealthy)
        {
         state.journalWriteFailures++;
         logger.Warning("Analytics trade journal header/seek failed; error=" +
                        IntegerToString(GetLastError()));
        }
     }
   state.eventJournalHealthy = session.eventHealthy;
   state.tradeJournalHealthy = session.tradeHealthy;
   return session.eventHealthy && session.tradeHealthy;
  }

bool GGJournalWriteEvent(GGJournalSession &session,
                         const ENUM_GG_JOURNAL_MODE mode,
                         const GGJournalRow &row,
                         GoldGuardRuntimeState &state,
                         GoldGuardLogger &logger)
  {
   if(!session.writesAllowed || mode == GG_JOURNAL_DISABLED) return true;
   if(row.eventType == GG_EVENT_STRATEGY_EVALUATION &&
      mode != GG_JOURNAL_FULL_RESEARCH) return true;
   if(!session.eventHealthy) return false;
   if(!FileSeek(session.eventsHandle, 0, SEEK_END))
     {
      session.eventHealthy = false;
      state.eventJournalHealthy = false;
      state.analyticsReady = false;
      state.journalWriteFailures++;
      logger.Warning("Analytics event journal seek failed; error=" +
                     IntegerToString(GetLastError()));
      return false;
     }
   ResetLastError();
   const uint written = FileWrite(session.eventsHandle, "1", session.id,
      GGJournalTime(row.serverTime), GGJournalEventText(row.eventType),
      GGJournalSafeText(row.symbol), GGJournalSafeText(row.timeframe),
      GGJournalTime(row.signalBarTime), GGJournalSafeText(row.direction),
      GGJournalSafeText(row.strategyReason), GGJournalSafeText(row.h1Trend),
      row.entryReference, row.stopLoss, row.target, row.filterPass,
      GGJournalSafeText(row.filterReason), row.riskApproved,
      GGJournalSafeText(row.riskReason), row.riskVolume, row.allowedRiskMoney,
      row.estimatedLossMoney, row.estimatedRiskPercent, row.executionMode,
      row.orderCheckRetcode, row.serverRetcode, row.orderTicket,
      row.dealTicket, row.positionTicket, row.positionIdentifier,
      row.netPnl, row.rMultiple, GGJournalSafeText(row.note));
   if(written == 0)
     {
      session.eventHealthy = false;
      state.eventJournalHealthy = false;
      state.analyticsReady = false;
      state.journalWriteFailures++;
      logger.Warning("Analytics event journal write failed; error=" +
                     IntegerToString(GetLastError()));
      return false;
     }
   state.journalEventsWritten++;
   if(row.eventType == GG_EVENT_EXECUTION_RESULT ||
      row.eventType == GG_EVENT_POSITION_CLOSED)
      FileFlush(session.eventsHandle);
   return true;
  }

void GGJournalPeriodicFlush(GGJournalSession &session, const int seconds)
  {
   if(!session.writesAllowed) return;
   const datetime now = TimeCurrent();
   if(now - session.lastFlushTime < seconds) return;
   if(session.eventHealthy) FileFlush(session.eventsHandle);
   if(session.tradeHealthy) FileFlush(session.tradesHandle);
   session.lastFlushTime = now;
  }

void GGJournalClose(GGJournalSession &session)
  {
   if(session.eventsHandle != INVALID_HANDLE)
     {
      FileFlush(session.eventsHandle);
      FileClose(session.eventsHandle);
      session.eventsHandle = INVALID_HANDLE;
     }
   if(session.tradesHandle != INVALID_HANDLE)
     {
      FileFlush(session.tradesHandle);
      FileClose(session.tradesHandle);
      session.tradesHandle = INVALID_HANDLE;
     }
  }

#endif
