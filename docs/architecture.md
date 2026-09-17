# Architecture

Phase 8 adds observer-only research journaling and performance metrics to the existing Market Data, Filter, Risk, Strategy, Execution, and PositionManager pipeline. MarketData reads and validates `MqlRates`, current ticks, and synchronization state. BarManager owns separate M15 and H1 opening-time baselines, history readiness, and new-bar event counts.

```text
Market Data → SignalEngine → FilterManager → RiskManager → ExecutionValidator → TradeExecutor
               ├── StrategyMath
               ├── TrendDetector
               ├── PullbackDetector
               └── StopPlanner
```

SignalEngine reads closed H1/M15 bars only. Manual EMA and Wilder ATR are calculated in StrategyMath. The strategy produces direction and a suggested stop but owns no volume or execution code. At a new M15 event, the EA obtains a current entry reference only after a signal exists, evaluates filters afresh, then asks RiskManager only after filter PASS. An approved signal reaches the execution engine; a fresh tick, filters, risk decision, and broker rules are checked again before OrderCheck.

RiskManager is the single decision entry point. RiskHistory reconstructs GoldGuard-owned position lifecycles from entry magic and `DEAL_POSITION_ID`, including manual exits, while excluding unrelated account operations. RiskGuards owns loss, drawdown, and count checks. PositionSizer validates broker prices and volume and uses read-only `OrderCalcProfit` to estimate stop loss. Mixed or incomplete ownership fails closed. History is refreshed periodically and before a hypothetical decision.

```text
FilterManager
├── SpreadFilter
├── SessionFilter
└── VolatilityFilter
```

FilterManager is the future Strategy's market-condition decision entry point. Spread and volatility medians use closed M15 bars and refresh on BarManager's new-M15 event or history recovery. The live spread and broker trading session are checked independently of candle transitions. Filter Engine Ready describes usable configuration/data; Current Conditions PASS describes the latest evaluation. A wide spread rejects current conditions without breaking the engine.

The current/forming bar is shift 0. The latest closed bar is shift 1. Historical closed-bar arrays exclude shift 0 and are indexed oldest to newest after explicit non-series indexing and chronological validation; gaps across market closures are allowed. A first successful read primes the baseline without emitting an event. Subsequent opening-time changes commit state once before any debug log, preventing duplicate events. Unsynchronized or incomplete history is retried on later ticks without blocking initialization. Data readiness requires both timeframes and remains distinct from Phase 1 environment readiness.

Broker contract specifications remain runtime-discovered and never hardcoded. Environment, market-data, risk, filter, and strategy readiness are distinct diagnostics. No MetaTrader indicator handles are used. Execution is restricted to explicitly enabled demo market orders. The demo-account safety gate remains enabled by default. Project semantic version is 0.9.0; `#property version` remains omitted before GoldGuard 1.0.

## Current directional flow

```text
Market Data
    ↓
SignalEngine
    ↓
Strategy Signal
    ↓
Safety Filters
    ↓
Risk Manager
    ↓
ExecutionValidator → TradeExecutor → ExecutionTracker
```

ExecutionValidator re-reads order, trade, fill, tick-size, stop, and freeze rules. TradeExecutor builds a native MqlTradeRequest with mandatory SL/TP, runs OrderCheck, and sends once only in DEMO_LIVE on a demo account. ExecutionTracker records attempts and relevant trade transactions. DISABLED only logs; default CHECK_ONLY checks but never sends. No pending orders or manual position closing exist. PositionManager runs separately on a bounded timer after entry. The filter and risk diagnostics remain independent from live strategy signals.

The session filter enumerates broker-defined trading intervals for the current server day and checks previous-day intervals that wrap past midnight. A broker interval of 00:00–00:00 is interpreted as a full-day session; any other equal start/end is ambiguous and rejected. Without reliable schedule metadata, it fails closed. The volatility cache requests N+2 closed M15 bars: the oldest supplies previous close, the next N supply baseline true ranges, and the newest supplies the latest true range. The newest bar is never included in its own median.

## Execution modules and safety boundary

```text
Execution/
├── ExecutionValidator.mqh  Final signal, tick, account, and broker-rule checks
├── TradeExecutor.mqh       Protected request, margin preflight, OrderCheck, optional OrderSend
├── ExecutionTracker.mqh    Attempt identity and OnTradeTransaction logging
├── PositionState.mqh       Owned-position snapshot, R math, and stop invariants
├── PositionRecovery.mqh    Opening order/deal recovery by position identifier
└── PositionManager.mqh     Timer-based break-even/trailing and demo-only SLTP
```

The signal carries the server time at which the live closed-bar strategy evaluation produced it. This is distinct from the confirmation candle's opening time. The latter remains the stable symbol/magic/bar/direction attempt identity. Once OrderCheck is entered, that identity is locked until EA restart. It is not persisted across restarts. RiskManager refreshes account history and open-position counts before final sizing, so obvious existing positions are still guarded. Real and contest accounts cannot reach OrderSend, even when the earlier environment demo preference is disabled.

## After-entry flow

```text
All account positions → magic ownership filter → ticket + identifier snapshot
    → HistorySelectByPosition(identifier) → original entry, SL, TP, fixed 1R
    → current R from fresh bid/ask → optional break-even / closed-M15 trailing
    → choose the safer candidate → re-read broker stop/freeze/tick rules
    → OrderCheck → optional demo-only TRADE_ACTION_SLTP with current TP preserved
```

The timer scans all symbols at the configured interval. Each position uses its current ticket for hedging-safe modifications and its stable identifier for lifecycle recovery and exit history. Ambiguous opening history or changed netting entry price leaves R-based management limited. The current SL is never used to reconstruct initial risk. Trailing bar time is tracked per position, so structural trailing runs only after a new closed M15 bar. The manager locks each exact requested SL before broker calls; any later request needs a strictly safer candidate. A successful server retcode is followed by an authoritative position re-selection. Exit detection is observation only, and RiskHistory continues to own realized P/L accounting.

## Analytics observer path

```text
Existing Strategy → Filters → Risk → Execution → PositionManager
           │           │        │        │             │
           └───────────┴────────┴────────┴─────────────→ AnalyticsManager
                                                    ├── Journal.mqh
                                                    └── Metrics.mqh
```

Analytics receives existing decisions and authoritative trade history; it never feeds an approval, volume, stop, or order request back into the trading modules. The only additions to Execution and PositionManager are result metadata for observation. Strategy, Filter, and Risk rules remain unchanged. `OnTradeTransaction` queues relevant deal identifiers; the timer waits for a completed position lifecycle before writing one trade row and refreshing history metrics. Partial exits stay open and are not finalized.

`Journal.mqh` uses per-attachment version-1 CSV files in the MQL5 sandbox with sanitized names/text, append-only seeks, one header per file, and periodic/important-event flushes. Event rows are queued in memory during the trading path and drained by the timer. `Metrics.mqh` groups trading deals by `DEAL_POSITION_ID` and follows RiskHistory's earliest-entry magic and mixed-origin fail-closed ownership rule. Manual closing deals are included even when their own magic differs. Completed trades are sorted by lifecycle close time for streaks and the realized closed-trade money drawdown. A positive history-days setting filters close dates; full earlier history remains necessary to establish opening ownership. Metrics and journal health are separate from trading readiness.
