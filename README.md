# GoldGuard

GoldGuard is a modular MetaTrader 5 Expert Advisor project intended to research and eventually execute conservative algorithmic trading strategies with strong risk controls.

**Phase 8 adds research journaling and descriptive performance analytics.** Analytics observes the existing pipeline and does not control trading. `GG_EXECUTION_CHECK_ONLY` remains the default; real-account entries and modifications remain unavailable.

- Project semantic version: **0.9.0**. `#property version` remains omitted until 1.0 to avoid MetaEditor's Market-format warning for pre-1.0 versions.
- Current phase: **8 — Research Journal & Performance Analytics**
- Status: demo-only entry and optional safer-stop management with observer-only analytics

## Architecture

`src/GoldGuard.mq5` owns the EA lifecycle and signal → filters → risk → execution pipeline. `src/Core/` contains configuration, logging, runtime state, and broker discovery. `src/Market/` handles M15/H1 data. `src/Strategy/` calculates manual EMA/Wilder ATR, H1 trend, M15 pullback/confirmation, and swing stops. `src/Filters/` checks market safety; `src/Risk/` checks monetary and account risk. `src/Execution/` validates, checks, and optionally sends a protected demo market request, then logs transactions and monitors GoldGuard-owned positions across symbols. `src/Analytics/` records research events and calculates completed-trade metrics from terminal history. See [strategy](docs/strategy.md), [architecture](docs/architecture.md), and [risk policy](docs/risk-policy.md).

## Repository structure

```text
docs/              Architecture and future-phase placeholders
src/GoldGuard.mq5  Expert Advisor entry point
src/Core/           Configuration, logger, types, runtime state, broker environment
src/Market/         Read-only MarketData and BarManager
src/Risk/           RiskHistory, RiskGuards, PositionSizer, RiskManager
src/Filters/        SpreadFilter, SessionFilter, VolatilityFilter, FilterManager
src/Strategy/       StrategyMath, TrendDetector, PullbackDetector, StopPlanner, SignalEngine
src/Execution/      ExecutionValidator, TradeExecutor, ExecutionTracker, PositionState, PositionRecovery, PositionManager
src/Analytics/      Journal, Metrics, AnalyticsManager
research/           Reserved backtest, report, and Monte Carlo directories
tools/              Reserved
```

## Requirements and manual installation

MetaTrader 5 and MetaEditor with MQL5 support are required to compile and run the EA. Copy the **contents** of `src/` into the MetaTrader data folder, preserving this layout:

```text
MQL5/
└── Experts/
    └── GoldGuard/
        ├── GoldGuard.mq5
        ├── Core/
        │   ├── BrokerEnvironment.mqh
        │   ├── Config.mqh
        │   ├── Types.mqh
        │   ├── Logger.mqh
        │   └── RuntimeState.mqh
        ├── Market/
        │   ├── MarketData.mqh
        │   └── BarManager.mqh
        ├── Risk/
        │   ├── RiskHistory.mqh
        │   ├── RiskGuards.mqh
        │   ├── PositionSizer.mqh
        │   └── RiskManager.mqh
        ├── Filters/
        │   ├── SpreadFilter.mqh
        │   ├── SessionFilter.mqh
        │   ├── VolatilityFilter.mqh
        │   └── FilterManager.mqh
        ├── Strategy/
        │   ├── StrategyMath.mqh
        │   ├── TrendDetector.mqh
        │   ├── PullbackDetector.mqh
        │   ├── StopPlanner.mqh
        │   └── SignalEngine.mqh
        ├── Execution/
            ├── ExecutionValidator.mqh
            ├── TradeExecutor.mqh
            ├── ExecutionTracker.mqh
            ├── PositionState.mqh
            ├── PositionRecovery.mqh
            └── PositionManager.mqh
        └── Analytics/
            ├── Journal.mqh
            ├── Metrics.mqh
            └── AnalyticsManager.mqh
```

In MetaTrader, use **File → Open Data Folder** to locate its `MQL5/Experts/` directory. Open `GoldGuard.mq5` in MetaEditor and press **F7** to compile. Check the compiler pane for errors and warnings. Refresh the Navigator in MetaTrader, then attach **GoldGuard** to any chart.

## Expected Phase 8 behavior

Initialization logs the Phase 1 environment report, then checks M15 and H1 timeseries synchronization and requests `InpHistoryBars` closed bars per timeframe (default 500, allowed 50–5000). Missing history leaves the EA attached; subsequent ticks retry without a blocking wait. Market data readiness is separate from environment readiness. `InpRequireDemoAccount` remains enabled by default. Each tick increments a counter and checks both timeframes for bar transitions; execution requires every later gate, an approved live signal, and explicit DEMO_LIVE mode.

Shift **0** is the current, forming candle. Shift **1** is the latest closed candle. `GGGetClosedBars` excludes shift 0 and returns valid closed `MqlRates` in **oldest → newest** order, so the last element is the latest closed candle. The manager primes current bar times on first successful load without emitting a new-bar event. Later opening-time changes emit one event per timeframe; debug logging shows the newly closed candle once.

With `InpEnableDebugLogs = true`, GoldGuard logs the latest closed M15 and H1 candles, current tick snapshot at startup, and new-bar events. Default logging avoids a message per tick.

The Risk Engine validates its seven conservative inputs, reads GoldGuard-owned deal history, tracks runtime equity drawdown, and reports its readiness. It sizes hypothetical BUY/SELL candidates with MetaTrader's read-only `OrderCalcProfit` estimate, broker volume rules, and a strict minimum-volume risk check. A rejected candidate carries an explicit reason. With debug logging enabled, the EA attempts one synthetic risk diagnostic using the latest closed M15 low and current ask when prerequisites are ready. This is **not a trading signal** and sends no order.

The Filter Engine validates its inputs and caches medians from closed M15 bars. The spread check compares live bid/ask spread against historical median × multiplier and, when configured, an absolute cap. The session check uses broker trading-session metadata and server time; no market hours are hardcoded. The volatility check compares the latest closed M15 true range with the median of preceding closed bars. Current conditions are checked periodically, while cached baselines refresh on a new M15 bar or history recovery. Debug mode adds one separate synthetic filter diagnostic. A filter PASS alone never sends an order.

Strategy V1 reads only closed H1/M15 bars and evaluates a live signal only on a new M15 bar. H1 EMA 50/200 and ATR 14 define trend; M15 EMA 20, ATR 14, pullback touch/depth, and a confirming candle define a setup. A five-bar swing and ATR buffer define the suggested stop; a default 2R target is recalculated from the final fresh entry for execution. A signal gets a fresh tick, fresh FilterManager decision, then RiskManager decision only after filter PASS. Approval enters the execution engine. It rechecks a fresh tick, filters, risk, broker capabilities, stop, and target before checking a request. Debug mode can show a separate one-time strategy snapshot that is never counted as a live signal.

`InpMagicNumber` identifies GoldGuard-owned position lifecycles, open positions, requests, and transaction logs. The magic number is authoritative; the short request comment is not.

## Current limitations

No manual closing, partial closing, or volume scaling exists. Entry-attempt and exact SL-request locks are runtime-scoped and do not survive restart; position state is rediscovered from terminal state and opening history. Missing broker session metadata or insufficient closed-bar samples rejects current conditions. History ownership ambiguity fails closed. The drawdown high-water mark and loss latches are runtime-scoped and do not survive EA restart. `OrderCalcProfit` is an estimate; slippage, gaps, and future commissions can make realized loss larger. Strategy signals are not evidence of profitability. This phase is not production ready; historical metrics are descriptive and do not establish future performance. Manual checks are described in [testing](docs/testing.md).

## Execution modes and initial test

- `GG_EXECUTION_DISABLED`: approved signals are logged; no `OrderCheck` or `OrderSend`.
- `GG_EXECUTION_CHECK_ONLY` (**default and recommended initial test mode**): builds a fully protected market request, runs `OrderCalcMargin` and `OrderCheck`, logs the result, and never sends. Wait for a natural Strategy V1 signal and verify that zero new positions appear.
- `GG_EXECUTION_DEMO_LIVE`: after all fresh gates and successful `OrderCheck`, calls synchronous `OrderSend` once, only when `ACCOUNT_TRADE_MODE_DEMO` is true at send time. Manually select this mode only after checking request diagnostics on a demo account. Setting `InpRequireDemoAccount=false` cannot enable real-account execution.

`InpMaxSignalAgeSeconds` defaults to 60 (allowed 1–300); `InpMaxDeviationPoints` defaults to 20 (allowed 0–1000) and applies to Instant/Request execution. A checked or sent signal is locked for the current EA run and never automatically retried, including after a timeout, rejection, or partial fill. The entry request includes both the unchanged Strategy SL and a fresh, tick-aligned TP.

## Position management and restart recovery

On attachment and then on a timer, GoldGuard scans all account positions and selects only `POSITION_MAGIC == InpMagicNumber`. It tracks the current `POSITION_TICKET` for SLTP requests and the distinct `POSITION_IDENTIFIER` for `HistorySelectByPosition` recovery. The opening GoldGuard order supplies original SL/TP; matching entry deals supply the initial entry price. The original risk distance stays fixed even after the live SL moves. Ambiguous or unavailable opening history leaves the position in `LIMITED` monitoring state: no R-based modification is attempted. A position with no current SL produces a critical warning; GoldGuard does not invent a replacement or close it.

`InpBreakEvenEnabled=false` and `InpTrailingStopEnabled=false` are the defaults. When enabled, break-even starts at 1R and proposes the entry stop with 0R offset. Structural trailing starts at 1.5R and uses the latest **closed** M15 bars, a three-bar swing, and 0.25 ATR buffer; its structure is recalculated only when a new M15 bar closes. Both features propose only a stricter stop. BUY stops align downward and SELL stops upward to the broker tick grid. The existing TP is copied unchanged into every `TRADE_ACTION_SLTP` request.

`GG_EXECUTION_DISABLED` monitors only. `GG_EXECUTION_CHECK_ONLY` may run `OrderCheck` for a proposed safer stop but never sends it. `GG_EXECUTION_DEMO_LIVE` can send a single SLTP request only on a demo account after a successful check and a fresh position, tick, stop-level, and freeze-level validation. Real and contest accounts are monitoring-only, regardless of `InpRequireDemoAccount`. GoldGuard does not manually close, partially close, scale in, or scale out. Existing RiskHistory remains authoritative for realized P/L.

## Research journal and analytics

`InpAnalyticsEnabled=true` enables an observer that never approves or rejects a trade. `InpJournalMode=GG_JOURNAL_SIGNALS_AND_TRADES` is the default: it records session, signal, filter/risk, execution, position, modification, and close events. `GG_JOURNAL_FULL_RESEARCH` additionally records each live new-M15 Strategy evaluation and its existing diagnostics. `GG_JOURNAL_DISABLED` writes no CSV files while historical metrics may still run. Journaling defaults on in Strategy Tester and off in optimization.

Each attachment gets a distinct `<session>_events.csv` and `<session>_trades.csv` under the relative `GoldGuard\journal\` path in the MQL5 file sandbox. There are no absolute OS paths or credentials. The event schema is version 1 and fixed across event types; unused fields are blank or default. Event rows are queued in memory during trading callbacks and written by the timer, with a default ten-second periodic flush. A file failure is logged and marks the affected journal unhealthy without changing trading decisions.

The trade ledger contains only completed GoldGuard lifecycles finalized during the current attachment. Historical metrics use authoritative terminal deals/orders, never the CSV. Ownership follows the earliest opening magic plus `DEAL_POSITION_ID`; manual and partial exits remain in the same lifecycle. Net result includes profit, commission, swap, and fee. `InpAnalyticsHistoryDays=0` reports all practically available completed GoldGuard history; a positive value filters by **close time** to the last N server days while still reading earlier entries to establish ownership. Full-history scans run at initialization, after a confirmed closure, and deinitialization, not every tick.

Win rate divides wins by **all completed trades including breakevens**. Average loss is a negative money value. Gross profit and gross loss sum positive and absolute negative **net lifecycle** results. Profit factor and payoff ratio show N/A when their denominator is unavailable. The closed-trade money drawdown is calculated from the cumulative realized GoldGuard trade curve, distinct from the Phase 3 runtime account-equity drawdown percentage. R uses original opening SL and broker-aware `OrderCalcProfit` only when source data and account-currency valuation are reliable; missing original risk is never inferred from a moved stop. Runtime funnel rates are labeled CURRENT SESSION; historical trade metrics are labeled SELECTED HISTORICAL GOLDGUARD TRADES.
