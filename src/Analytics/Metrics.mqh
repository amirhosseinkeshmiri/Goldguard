#ifndef GOLDGUARD_METRICS_MQH
#define GOLDGUARD_METRICS_MQH

struct GGTradeLifecycle
  {
   ulong id;
   string symbol;
   ENUM_POSITION_TYPE type;
   ulong openingOrder;
   bool firstEntryKnown;
   bool owned;
   bool sawGoldGuardDeal;
   bool sawOtherEntry;
   bool sawReversal;
   bool active;
   bool sawExit;
   bool multipleEntryOrders;
   bool exitReasonMixed;
   long firstEntryMsc;
   long lastExitMsc;
   long lastExitReason;
   ulong lastExitTicket;
   datetime openTime;
   datetime closeTime;
   double entryVolume;
   double exitVolume;
   double entryValue;
   double exitValue;
   double averageEntry;
   double averageExit;
   double initialSL;
   double initialTP;
   double initialRiskMoney;
   bool rAvailable;
   double rMultiple;
   double grossProfit;
   double commission;
   double swap;
   double fee;
   double netResult;
   string resultClass;
  };

struct GGPerformanceMetrics
  {
   bool valid;
   int totalClosedTrades;
   int wins;
   int losses;
   int breakevens;
   double winRate;
   bool winRateValid;
   double grossProfit;
   double grossLoss;
   double netProfit;
   double totalCommission;
   double totalSwap;
   double totalFees;
   double averageTrade;
   double averageWin;
   double averageLoss;
   bool averageWinValid;
   bool averageLossValid;
   double profitFactor;
   bool profitFactorValid;
   double payoffRatio;
   bool payoffRatioValid;
   int maxConsecutiveWins;
   int maxConsecutiveLosses;
   int currentStreak;
   double maxClosedTradeDrawdownMoney;
   int rSampleCount;
   double totalR;
   double averageR;
   double bestR;
   double worstR;
   int positiveR;
   int negativeR;
   bool rMetricsValid;
  };

string GGMetricResultClass(const double net)
  {
   if(net > 1e-8) return "WIN";
   if(net < -1e-8) return "LOSS";
   return "BREAKEVEN";
  }

void GGComputePerformance(const GGTradeLifecycle &trades[],
                          GGPerformanceMetrics &metrics)
  {
   ZeroMemory(metrics);
   metrics.valid = true;
   metrics.totalClosedTrades = ArraySize(trades);
   double cumulative = 0.0;
   double peak = 0.0;
   int win_streak = 0, loss_streak = 0;
   for(int i = 0; i < ArraySize(trades); i++)
     {
      const double net = trades[i].netResult;
      metrics.netProfit += net;
      metrics.totalCommission += trades[i].commission;
      metrics.totalSwap += trades[i].swap;
      metrics.totalFees += trades[i].fee;
      if(net > 1e-8)
        {
         metrics.wins++;
         metrics.grossProfit += net;
         win_streak++;
         loss_streak = 0;
         metrics.maxConsecutiveWins = MathMax(metrics.maxConsecutiveWins,
                                               win_streak);
         metrics.currentStreak = win_streak;
        }
      else if(net < -1e-8)
        {
         metrics.losses++;
         metrics.grossLoss += -net;
         loss_streak++;
         win_streak = 0;
         metrics.maxConsecutiveLosses = MathMax(metrics.maxConsecutiveLosses,
                                                 loss_streak);
         metrics.currentStreak = -loss_streak;
        }
      else
        {
         metrics.breakevens++;
         win_streak = 0;
         loss_streak = 0;
         metrics.currentStreak = 0;
        }
      cumulative += net;
      peak = MathMax(peak, cumulative);
      metrics.maxClosedTradeDrawdownMoney = MathMax(
         metrics.maxClosedTradeDrawdownMoney, peak - cumulative);
      if(trades[i].rAvailable)
        {
         const double r = trades[i].rMultiple;
         if(metrics.rSampleCount == 0)
           {
            metrics.bestR = r;
            metrics.worstR = r;
           }
         else
           {
            metrics.bestR = MathMax(metrics.bestR, r);
            metrics.worstR = MathMin(metrics.worstR, r);
           }
         metrics.rSampleCount++;
         metrics.totalR += r;
         if(r > 1e-9) metrics.positiveR++;
         if(r < -1e-9) metrics.negativeR++;
        }
     }
   if(metrics.totalClosedTrades > 0)
     {
      metrics.winRateValid = true;
      metrics.winRate = 100.0 * metrics.wins / metrics.totalClosedTrades;
      metrics.averageTrade = metrics.netProfit / metrics.totalClosedTrades;
     }
   if(metrics.wins > 0)
     {
      metrics.averageWinValid = true;
      metrics.averageWin = metrics.grossProfit / metrics.wins;
     }
   if(metrics.losses > 0)
     {
      metrics.averageLossValid = true;
      metrics.averageLoss = -metrics.grossLoss / metrics.losses;
      metrics.profitFactorValid = true;
      metrics.profitFactor = metrics.grossProfit / metrics.grossLoss;
     }
   if(metrics.averageWinValid && metrics.averageLossValid)
     {
      metrics.payoffRatioValid = true;
      metrics.payoffRatio = metrics.averageWin / MathAbs(metrics.averageLoss);
     }
   if(metrics.rSampleCount > 0)
     {
      metrics.rMetricsValid = true;
      metrics.averageR = metrics.totalR / metrics.rSampleCount;
     }
  }

bool GGMetricsSelfCheck()
  {
   if(GGMetricResultClass(10.0) != "WIN" ||
      GGMetricResultClass(-5.0) != "LOSS" ||
      GGMetricResultClass(0.0) != "BREAKEVEN") return false;
   GGTradeLifecycle samples[];
   ArrayResize(samples, 4);
   const double values[4] = {10.0, -5.0, 7.0, -2.0};
   for(int i = 0; i < 4; i++)
     {
      ZeroMemory(samples[i]);
      samples[i].netResult = values[i];
     }
   samples[0].rAvailable = true;
   samples[0].rMultiple = 1.0;
   samples[1].rAvailable = true;
   samples[1].rMultiple = -0.5;
   GGPerformanceMetrics metrics;
   GGComputePerformance(samples, metrics);
   if(metrics.wins != 2 || metrics.losses != 2 || metrics.breakevens != 0 ||
      MathAbs(metrics.netProfit - 10.0) > 1e-9 ||
      MathAbs(metrics.grossProfit - 17.0) > 1e-9 ||
      MathAbs(metrics.grossLoss - 7.0) > 1e-9 ||
      MathAbs(metrics.winRate - 50.0) > 1e-9 ||
      !metrics.profitFactorValid ||
      MathAbs(metrics.profitFactor - 17.0 / 7.0) > 1e-9 ||
      !metrics.payoffRatioValid ||
      MathAbs(metrics.payoffRatio - 8.5 / 3.5) > 1e-9 ||
      MathAbs(metrics.averageTrade - 2.5) > 1e-9 ||
      metrics.rSampleCount != 2 ||
      MathAbs(metrics.averageR - 0.25) > 1e-9 ||
      metrics.maxConsecutiveWins != 1 || metrics.maxConsecutiveLosses != 1 ||
      MathAbs(metrics.maxClosedTradeDrawdownMoney - 5.0) > 1e-9)
      return false;
   ArrayResize(samples, 4);
   samples[0].netResult = 10.0;
   samples[1].netResult = -5.0;
   samples[2].netResult = 7.0;
   samples[3].netResult = -8.0;
   GGComputePerformance(samples, metrics);
   return MathAbs(metrics.maxClosedTradeDrawdownMoney - 8.0) < 1e-9;
  }

int GGFindTradeLifecycle(const GGTradeLifecycle &trades[], const ulong id)
  {
   int lo = 0, hi = ArraySize(trades) - 1;
   while(lo <= hi)
     {
      const int mid = lo + (hi - lo) / 2;
      if(trades[mid].id == id) return mid;
      if(trades[mid].id < id) lo = mid + 1;
      else hi = mid - 1;
     }
   return -1;
  }

bool GGCollectCompletedTrades(const ulong magic, const int history_days,
                              GGTradeLifecycle &completed[],
                              GoldGuardLogger &logger)
  {
   ArrayResize(completed, 0);
   const datetime now = TimeCurrent();
   if(now <= 0) return false;
   // Full history is needed to establish ownership of positions opened before
   // the selected close-date range. Only closures inside that range are reported.
   ResetLastError();
   if(!HistorySelect(0, now))
     {
      logger.Warning("Analytics HistorySelect failed; error=" +
                     IntegerToString(GetLastError()));
      return false;
     }
   const int total = HistoryDealsTotal();
   ulong ids[];
   if(ArrayResize(ids, total) != total) return false;
   int id_count = 0;
   for(int i = 0; i < total; i++)
     {
      const ulong deal = HistoryDealGetTicket(i);
      if(deal == 0) return false;
      const long type = HistoryDealGetInteger(deal, DEAL_TYPE);
      if(!GGIsTradingDeal(type)) continue;
      const long id = HistoryDealGetInteger(deal, DEAL_POSITION_ID);
      if(id <= 0) return false;
      ids[id_count++] = (ulong)id;
     }
   ArrayResize(ids, id_count);
   if(id_count > 1) ArraySort(ids);
   int unique = 0;
   for(int i = 0; i < id_count; i++)
      if(unique == 0 || ids[i] != ids[unique - 1]) ids[unique++] = ids[i];
   ArrayResize(ids, unique);
   GGTradeLifecycle cycles[];
   if(ArrayResize(cycles, unique) != unique) return false;
   for(int i = 0; i < unique; i++)
     {
      ZeroMemory(cycles[i]);
      cycles[i].id = ids[i];
     }
   for(int i = 0; i < total; i++)
     {
      const ulong deal = HistoryDealGetTicket(i);
      const long type = HistoryDealGetInteger(deal, DEAL_TYPE);
      if(!GGIsTradingDeal(type)) continue;
      const ulong id = (ulong)HistoryDealGetInteger(deal, DEAL_POSITION_ID);
      const int index = GGFindTradeLifecycle(cycles, id);
      if(index < 0) return false;
      const long entry = HistoryDealGetInteger(deal, DEAL_ENTRY);
      const ulong deal_magic = (ulong)HistoryDealGetInteger(deal, DEAL_MAGIC);
      const long msc = HistoryDealGetInteger(deal, DEAL_TIME_MSC);
      const datetime when = (datetime)HistoryDealGetInteger(deal, DEAL_TIME);
      const double volume = HistoryDealGetDouble(deal, DEAL_VOLUME);
      const double price = HistoryDealGetDouble(deal, DEAL_PRICE);
      const double profit = HistoryDealGetDouble(deal, DEAL_PROFIT);
      const double commission = HistoryDealGetDouble(deal, DEAL_COMMISSION);
      const double swap = HistoryDealGetDouble(deal, DEAL_SWAP);
      const double fee = HistoryDealGetDouble(deal, DEAL_FEE);
      if(msc <= 0 || volume <= 0.0 || price <= 0.0 ||
         !MathIsValidNumber(volume) || !MathIsValidNumber(price) ||
         !MathIsValidNumber(profit) || !MathIsValidNumber(commission) ||
         !MathIsValidNumber(swap) || !MathIsValidNumber(fee)) return false;
      cycles[index].grossProfit += profit;
      if(deal_magic == magic) cycles[index].sawGoldGuardDeal = true;
      cycles[index].commission += commission;
      cycles[index].swap += swap;
      cycles[index].fee += fee;
      if(GGIsEntryDeal(entry))
        {
         if(deal_magic != magic) cycles[index].sawOtherEntry = true;
         const ulong order = (ulong)HistoryDealGetInteger(deal, DEAL_ORDER);
         if(!cycles[index].firstEntryKnown || msc < cycles[index].firstEntryMsc)
           {
            cycles[index].firstEntryKnown = true;
            cycles[index].firstEntryMsc = msc;
            cycles[index].openTime = when;
            cycles[index].owned = deal_magic == magic;
            cycles[index].type = type == DEAL_TYPE_BUY ?
               POSITION_TYPE_BUY : POSITION_TYPE_SELL;
            cycles[index].openingOrder = order;
            cycles[index].symbol = HistoryDealGetString(deal, DEAL_SYMBOL);
           }
         if(cycles[index].openingOrder != 0 &&
            cycles[index].openingOrder != order)
            cycles[index].multipleEntryOrders = true;
         cycles[index].entryVolume += volume;
         cycles[index].entryValue += volume * price;
        }
      if(entry == DEAL_ENTRY_INOUT) cycles[index].sawReversal = true;
      if(GGIsExitDeal(entry))
        {
         cycles[index].sawExit = true;
         cycles[index].exitVolume += volume;
         cycles[index].exitValue += volume * price;
         const long reason = HistoryDealGetInteger(deal, DEAL_REASON);
         if(cycles[index].lastExitMsc > 0 &&
            reason != cycles[index].lastExitReason)
            cycles[index].exitReasonMixed = true;
         if(msc > cycles[index].lastExitMsc ||
            (msc == cycles[index].lastExitMsc &&
             deal > cycles[index].lastExitTicket))
           {
            cycles[index].lastExitMsc = msc;
            cycles[index].lastExitTicket = deal;
            cycles[index].lastExitReason = reason;
            cycles[index].closeTime = when;
           }
        }
     }
   for(int i = 0; i < PositionsTotal(); i++)
     {
      const ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || !PositionSelectByTicket(ticket)) return false;
      const ulong id = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
      const int index = GGFindTradeLifecycle(cycles, id);
      if(index >= 0) cycles[index].active = true;
      if((ulong)PositionGetInteger(POSITION_MAGIC) == magic && index < 0)
         return false;
     }
   const datetime cutoff = history_days == 0 ? 0 :
      now - (datetime)((long)history_days * 86400);
   for(int i = 0; i < unique; i++)
     {
      if(!cycles[i].owned)
        {
         if(cycles[i].sawGoldGuardDeal)
           {
            logger.Warning("Analytics GoldGuard deal has foreign opening ownership; id=" +
                           (string)cycles[i].id);
            return false;
           }
         continue;
        }
      if(cycles[i].sawOtherEntry || cycles[i].sawReversal ||
         !cycles[i].firstEntryKnown || cycles[i].symbol == "")
        {
         logger.Warning("Analytics owned lifecycle is mixed or incomplete; id=" +
                        (string)cycles[i].id);
         return false;
        }
      if(cycles[i].active || !cycles[i].sawExit ||
         cycles[i].closeTime < cutoff) continue;
      const double tolerance = MathMax(1e-7,
         cycles[i].entryVolume * 1e-6);
      if(cycles[i].entryVolume <= 0.0 ||
         MathAbs(cycles[i].exitVolume - cycles[i].entryVolume) > tolerance)
        {
         logger.Warning("Analytics lifecycle volume incomplete; id=" +
                        (string)cycles[i].id);
         return false;
        }
      cycles[i].averageEntry = cycles[i].entryValue / cycles[i].entryVolume;
      cycles[i].averageExit = cycles[i].exitValue / cycles[i].exitVolume;
      cycles[i].netResult = cycles[i].grossProfit + cycles[i].commission +
                            cycles[i].swap + cycles[i].fee;
      cycles[i].resultClass = GGMetricResultClass(cycles[i].netResult);
      if(!cycles[i].multipleEntryOrders && cycles[i].openingOrder != 0 &&
         (ulong)HistoryOrderGetInteger(cycles[i].openingOrder,
                                       ORDER_MAGIC) == magic &&
         (ulong)HistoryOrderGetInteger(cycles[i].openingOrder,
                                       ORDER_POSITION_ID) == cycles[i].id)
        {
         cycles[i].initialSL = HistoryOrderGetDouble(cycles[i].openingOrder,
                                                      ORDER_SL);
         cycles[i].initialTP = HistoryOrderGetDouble(cycles[i].openingOrder,
                                                      ORDER_TP);
         const bool stop_valid = cycles[i].type == POSITION_TYPE_BUY ?
            cycles[i].initialSL > 0.0 &&
            cycles[i].initialSL < cycles[i].averageEntry :
            cycles[i].initialSL > cycles[i].averageEntry;
         if(stop_valid)
           {
            double loss = 0.0;
            string profit_currency = "";
            const ENUM_ORDER_TYPE order_type =
               cycles[i].type == POSITION_TYPE_BUY ? ORDER_TYPE_BUY :
                                                     ORDER_TYPE_SELL;
            // Current FX conversion cannot reconstruct historical account-
            // currency risk reliably when profit and account currencies differ.
            if(SymbolInfoString(cycles[i].symbol, SYMBOL_CURRENCY_PROFIT,
                                profit_currency) &&
               profit_currency == AccountInfoString(ACCOUNT_CURRENCY) &&
               OrderCalcProfit(order_type, cycles[i].symbol,
               cycles[i].entryVolume, cycles[i].averageEntry,
               cycles[i].initialSL, loss) &&
               MathIsValidNumber(loss) && loss < -1e-8)
              {
               cycles[i].initialRiskMoney = -loss;
               cycles[i].rAvailable = true;
               cycles[i].rMultiple = cycles[i].netResult /
                                      cycles[i].initialRiskMoney;
              }
           }
        }
      const int next = ArraySize(completed);
      if(ArrayResize(completed, next + 1) != next + 1) return false;
      completed[next] = cycles[i];
     }
   // Chronological completion order drives streak and realized drawdown.
   for(int i = 1; i < ArraySize(completed); i++)
     {
      GGTradeLifecycle current = completed[i];
      int j = i - 1;
      while(j >= 0 &&
            (completed[j].lastExitMsc > current.lastExitMsc ||
             (completed[j].lastExitMsc == current.lastExitMsc &&
              completed[j].id > current.id)))
        {
         completed[j + 1] = completed[j];
         j--;
        }
      completed[j + 1] = current;
     }
   return true;
  }

#endif
