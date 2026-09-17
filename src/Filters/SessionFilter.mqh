#ifndef GOLDGUARD_SESSION_FILTER_MQH
#define GOLDGUARD_SESSION_FILTER_MQH

bool GGSessionContains(const int start, const int end, const int current,
                       const bool previous_day)
  {
   if(start == end) return start == 0 && !previous_day; // 00:00–00:00 = full day
   if(start < end) return !previous_day && current >= start && current < end;
   if(previous_day) return current < end;
   return current >= start;
  }

bool GGSessionMathCheck()
  {
   return GGSessionContains(32400, 61200, 43200, false) &&
          !GGSessionContains(32400, 61200, 64800, false) &&
          GGSessionContains(79200, 7200, 82800, false) &&
          GGSessionContains(79200, 7200, 3600, true) &&
          !GGSessionContains(79200, 7200, 43200, false);
  }

// Return whether metadata was usable. A day without sessions is distinct from
// an unavailable broker schedule only if another day has usable metadata.
bool GGReadSessionDay(const string symbol, const ENUM_DAY_OF_WEEK day,
                      const int seconds, const bool previous_day,
                      bool &found, bool &open)
  {
   found = false;
   open = false;
   for(uint index = 0; index < 32; index++)
     {
      datetime from = 0, to = 0;
      ResetLastError();
      if(!SymbolInfoSessionTrade(symbol, day, index, from, to)) return true;
      found = true;
      const int start = (int)((long)from % 86400);
      const int end = (int)((long)to % 86400);
      if(start < 0 || end < 0 || start >= 86400 || end >= 86400 ||
         (start == end && start != 0)) return false;
      if(GGSessionContains(start, end, seconds, previous_day)) open = true;
     }
   return false; // unexpected number of sessions: fail closed
  }

bool GGEvaluateSession(const string symbol, GGFilterDecision &decision)
  {
   const datetime now = TimeCurrent();
   MqlDateTime tm;
   if(now <= 0 || !TimeToStruct(now, tm))
     {
      decision.reason = GG_FILTER_REJECT_SESSION_DATA_UNAVAILABLE;
      return false;
     }
   const int seconds = tm.hour * 3600 + tm.min * 60 + tm.sec;
   bool today_found = false, today_open = false;
   if(!GGReadSessionDay(symbol, (ENUM_DAY_OF_WEEK)tm.day_of_week,
                        seconds, false, today_found, today_open))
     {
      decision.reason = GG_FILTER_REJECT_SESSION_DATA_UNAVAILABLE;
      return false;
     }
   bool previous_found = false, previous_open = false;
   const int previous = (tm.day_of_week + 6) % 7;
   if(!GGReadSessionDay(symbol, (ENUM_DAY_OF_WEEK)previous,
                        seconds, true, previous_found, previous_open))
     {
      decision.reason = GG_FILTER_REJECT_SESSION_DATA_UNAVAILABLE;
      return false;
     }
   decision.brokerSessionOpen = today_open || previous_open;
   if(decision.brokerSessionOpen) return true;
   if(!today_found && !previous_found)
     {
      bool schedule_found = false;
      for(int day = 0; day < 7; day++)
        {
         bool found = false, ignored = false;
         if(!GGReadSessionDay(symbol, (ENUM_DAY_OF_WEEK)day,
                              seconds, false, found, ignored))
           {
            decision.reason = GG_FILTER_REJECT_SESSION_DATA_UNAVAILABLE;
            return false;
           }
         if(found) schedule_found = true;
        }
      if(!schedule_found)
        {
         decision.reason = GG_FILTER_REJECT_SESSION_DATA_UNAVAILABLE;
         return false;
        }
     }
   decision.reason = GG_FILTER_REJECT_MARKET_SESSION_CLOSED;
   return false;
  }

#endif
