#ifndef GOLDGUARD_RISK_HISTORY_MQH
#define GOLDGUARD_RISK_HISTORY_MQH

struct GGPositionCycle
  {
   ulong id;
   bool firstEntryKnown;
   bool owned;
   bool sawGoldGuardEntry;
   bool sawGoldGuardDeal;
   bool sawOtherEntry;
   bool hasReversal;
   bool active;
   bool sawExit;
   bool streakProcessed;
   datetime firstEntryTime;
   long firstEntryMsc;
   long lastCloseMsc;
   double lifetimeNet;
   double dayNet;
   double weekNet;
  };

bool GGIsTradingDeal(const long deal_type)
  {
   return deal_type == DEAL_TYPE_BUY || deal_type == DEAL_TYPE_SELL;
  }

bool GGIsEntryDeal(const long entry)
  {
   return entry == DEAL_ENTRY_IN || entry == DEAL_ENTRY_INOUT;
  }

bool GGIsExitDeal(const long entry)
  {
   return entry == DEAL_ENTRY_OUT || entry == DEAL_ENTRY_OUT_BY ||
          entry == DEAL_ENTRY_INOUT;
  }

int GGFindPositionCycle(const ulong id, const ulong &ids[], const int count)
  {
   int low = 0;
   int high = count - 1;
   while(low <= high)
     {
      const int middle = low + (high - low) / 2;
      if(ids[middle] == id) return middle;
      if(ids[middle] < id) low = middle + 1;
      else high = middle - 1;
     }
   return -1;
  }

bool GGRiskPeriodStarts(const datetime now, datetime &day_start,
                        datetime &week_start)
  {
   if(now <= 0) return false;
   MqlDateTime server_date;
   if(!TimeToStruct(now, server_date)) return false;
   const int day_of_week = server_date.day_of_week;
   server_date.hour = 0;
   server_date.min = 0;
   server_date.sec = 0;
   day_start = StructToTime(server_date);
   week_start = day_start - ((day_of_week + 6) % 7) * 86400;
   return day_start > 0 && week_start > 0;
  }

bool GGReadDealInteger(const ulong ticket, const ENUM_DEAL_PROPERTY_INTEGER property,
                       long &value, int &error)
  {
   ResetLastError();
   if(!HistoryDealGetInteger(ticket, property, value))
     {
      error = GetLastError();
      return false;
     }
   return true;
  }

bool GGReadDealDouble(const ulong ticket, const ENUM_DEAL_PROPERTY_DOUBLE property,
                      double &value, int &error)
  {
   ResetLastError();
   if(!HistoryDealGetDouble(ticket, property, value))
     {
      error = GetLastError();
      return false;
     }
   return MathIsValidNumber(value);
  }

// Account-wide scan; ownership is attached to the earliest entry of a
// DEAL_POSITION_ID. A mixed-origin lifecycle fails closed.
bool GGReadRiskHistory(const ulong magic, GGRiskHistorySnapshot &snapshot,
                       GoldGuardLogger &logger)
  {
   ZeroMemory(snapshot);
   const datetime now = TimeCurrent();
   if(!GGRiskPeriodStarts(now, snapshot.dayStart, snapshot.weekStart))
     {
      logger.Warning("Risk history unavailable: server time or period conversion failed");
      return false;
     }
   ResetLastError();
   if(!HistorySelect(0, now))
     {
      snapshot.error = GetLastError();
      logger.Warning("HistorySelect failed; error " + IntegerToString(snapshot.error));
      return false;
     }
   const int total = HistoryDealsTotal();
   ulong ids[];
   if(ArrayResize(ids, total) != total)
     {
      logger.Warning("Risk history allocation failed");
      return false;
     }
   int id_count = 0;
   int error = 0;
   long raw = 0;
   for(int i = 0; i < total; i++)
     {
      const ulong ticket = HistoryDealGetTicket(i);
      if(ticket == 0 ||
         !GGReadDealInteger(ticket, DEAL_TYPE, raw, error))
        {
         snapshot.error = error;
         logger.Warning("Risk history deal identification failed; error " +
                        IntegerToString(error));
         return false;
        }
      if(!GGIsTradingDeal(raw)) continue;
      if(!GGReadDealInteger(ticket, DEAL_POSITION_ID, raw, error) || raw <= 0)
        {
         snapshot.error = error;
         logger.Warning("Trading deal has no valid position ID; error " +
                        IntegerToString(error));
         return false;
        }
      ids[id_count++] = (ulong)raw;
     }
   ArrayResize(ids, id_count);
   if(id_count > 1) ArraySort(ids);
   int unique_count = 0;
   for(int i = 0; i < id_count; i++)
     {
      if(unique_count == 0 || ids[i] != ids[unique_count - 1])
         ids[unique_count++] = ids[i];
     }
   ArrayResize(ids, unique_count);
   GGPositionCycle cycles[];
   if(ArrayResize(cycles, unique_count) != unique_count)
     {
      logger.Warning("Risk lifecycle allocation failed");
      return false;
     }
   for(int i = 0; i < unique_count; i++)
     {
      ZeroMemory(cycles[i]);
      cycles[i].id = ids[i];
     }

   for(int i = 0; i < total; i++)
     {
      const ulong ticket = HistoryDealGetTicket(i);
      if(ticket == 0 || !GGReadDealInteger(ticket, DEAL_TYPE, raw, error))
        {
         snapshot.error = error;
         logger.Warning("Risk history read failed; error " + IntegerToString(error));
         return false;
        }
      if(!GGIsTradingDeal(raw)) continue; // excludes deposits, credit, tax, interest
      if(!GGReadDealInteger(ticket, DEAL_POSITION_ID, raw, error))
        {
         snapshot.error = error;
         logger.Warning("Risk position ID unavailable; error " + IntegerToString(error));
         return false;
        }
      const int index = GGFindPositionCycle((ulong)raw, ids, unique_count);
      if(index < 0)
        {
         logger.Warning("Risk position ID missing from history index");
         return false;
        }
      long entry = 0, deal_magic = 0, deal_time = 0, deal_msc = 0;
      double profit = 0, commission = 0, swap = 0, fee = 0;
      string deal_symbol = "";
      ResetLastError();
      if(!HistoryDealGetString(ticket, DEAL_SYMBOL, deal_symbol) ||
         deal_symbol == "")
        {
         snapshot.error = GetLastError();
         logger.Warning("Trading deal symbol unavailable; error " +
                        IntegerToString(snapshot.error));
         return false;
        }
      if(!GGReadDealInteger(ticket, DEAL_ENTRY, entry, error) ||
         !GGReadDealInteger(ticket, DEAL_MAGIC, deal_magic, error) ||
         !GGReadDealInteger(ticket, DEAL_TIME, deal_time, error) ||
         !GGReadDealInteger(ticket, DEAL_TIME_MSC, deal_msc, error) ||
         !GGReadDealDouble(ticket, DEAL_PROFIT, profit, error) ||
         !GGReadDealDouble(ticket, DEAL_COMMISSION, commission, error) ||
         !GGReadDealDouble(ticket, DEAL_SWAP, swap, error) ||
         !GGReadDealDouble(ticket, DEAL_FEE, fee, error))
        {
         snapshot.error = error;
         logger.Warning("Risk history financial field unavailable; error " +
                        IntegerToString(error));
         return false;
        }
      const double net = profit + commission + swap + fee;
      if((ulong)deal_magic == magic) cycles[index].sawGoldGuardDeal = true;
      cycles[index].lifetimeNet += net;
      if(deal_time >= snapshot.dayStart) cycles[index].dayNet += net;
      if(deal_time >= snapshot.weekStart) cycles[index].weekNet += net;
      if(GGIsEntryDeal(entry))
        {
         if((ulong)deal_magic == magic) cycles[index].sawGoldGuardEntry = true;
         else cycles[index].sawOtherEntry = true;
         if(!cycles[index].firstEntryKnown || deal_msc < cycles[index].firstEntryMsc)
           {
            cycles[index].firstEntryKnown = true;
            cycles[index].firstEntryMsc = deal_msc;
            cycles[index].firstEntryTime = (datetime)deal_time;
            cycles[index].owned = ((ulong)deal_magic == magic);
           }
        }
      if(entry == DEAL_ENTRY_INOUT) cycles[index].hasReversal = true;
      if(GGIsExitDeal(entry))
        {
         cycles[index].sawExit = true;
         if(deal_msc > cycles[index].lastCloseMsc)
            cycles[index].lastCloseMsc = deal_msc;
        }
     }

   const int position_count = PositionsTotal();
   for(int i = 0; i < position_count; i++)
     {
      const ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || !PositionSelectByTicket(ticket))
        {
         logger.Warning("Open position lookup failed; error " +
                        IntegerToString(GetLastError()));
         return false;
        }
      long position_id = 0, position_magic = 0;
      ResetLastError();
      if(!PositionGetInteger(POSITION_IDENTIFIER, position_id) ||
         !PositionGetInteger(POSITION_MAGIC, position_magic) ||
         position_id <= 0)
        {
         logger.Warning("Open position identity unavailable; error " +
                        IntegerToString(GetLastError()));
         return false;
        }
      const int index = GGFindPositionCycle((ulong)position_id, ids, unique_count);
      if(index >= 0) cycles[index].active = true;
      if((ulong)position_magic == magic ||
         (index >= 0 && cycles[index].owned))
         snapshot.openGoldGuardPositions++;
      if((ulong)position_magic == magic && index < 0)
        {
         logger.Warning("GoldGuard position lacks entry history; rejecting");
         return false;
        }
      if((ulong)position_magic == magic && index >= 0 &&
         !cycles[index].owned)
        {
         logger.Warning("Open GoldGuard-magic position has ambiguous ownership; rejecting");
         return false;
        }
     }

   for(int i = 0; i < unique_count; i++)
     {
      if(cycles[i].sawGoldGuardDeal &&
         (!cycles[i].firstEntryKnown || !cycles[i].owned ||
          cycles[i].sawOtherEntry || cycles[i].hasReversal))
        {
         logger.Warning("Mixed, reversed, or incomplete GoldGuard lifecycle; rejecting");
         return false;
        }
      if(!cycles[i].owned) continue;
      if(!cycles[i].firstEntryKnown || !MathIsValidNumber(cycles[i].lifetimeNet) ||
         (!cycles[i].active && !cycles[i].sawExit))
        {
         logger.Warning("GoldGuard position lifecycle incomplete; rejecting");
         return false;
        }
      snapshot.dailyNetPnl += cycles[i].dayNet;
      snapshot.weeklyNetPnl += cycles[i].weekNet;
      if(cycles[i].firstEntryTime >= snapshot.dayStart)
         snapshot.tradesToday++;
     }

   // Completed lifecycles are ordered by last close time, not by deal count.
   for(int n = 0; n < unique_count; n++)
     {
      int latest = -1;
      for(int i = 0; i < unique_count; i++)
        {
         if(!cycles[i].owned || cycles[i].active || !cycles[i].sawExit ||
            cycles[i].streakProcessed ||
            cycles[i].lastCloseMsc < (long)snapshot.dayStart * 1000)
            continue;
         if(latest < 0 || cycles[i].lastCloseMsc > cycles[latest].lastCloseMsc)
            latest = i;
        }
      if(latest < 0) break;
      cycles[latest].streakProcessed = true;
      if(cycles[latest].lifetimeNet < -0.00000001)
         snapshot.consecutiveLosses++;
      else
         break;
     }
   snapshot.valid = true;
   return true;
  }

#endif
