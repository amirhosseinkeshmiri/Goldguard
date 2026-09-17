# GoldGuard

GoldGuard is a modular MetaTrader 5 Expert Advisor project intended to research and eventually execute conservative algorithmic trading strategies with strong risk controls.

**Phase 6 permits protected market orders on DEMO accounts only when explicitly set to `GG_EXECUTION_DEMO_LIVE`.** The default `GG_EXECUTION_CHECK_ONLY` builds and checks a request but never sends it. Real-account execution is unavailable in Phase 6.

- Project semantic version: **0.7.0**. `#property version` remains omitted until 1.0 to avoid MetaEditor's Market-format warning for pre-1.0 versions.
- Current phase: **6 — Safe Demo Execution Engine**
- Status: conservative execution preflight with optional demo-only order sending

## Architecture

`src/GoldGuard.mq5` owns the EA lifecycle and signal → filters → risk → execution pipeline. `src/Core/` contains configuration, logging, runtime state, and broker discovery. `src/Market/` handles M15/H1 data. `src/Strategy/` calculates manual EMA/Wilder ATR, H1 trend, M15 pullback/confirmation, and swing stops. `src/Filters/` checks market safety; `src/Risk/` checks monetary and account risk. `src/Execution/` validates, checks, and optionally sends a protected demo market request, then logs transactions. See [strategy](docs/strategy.md), [architecture](docs/architecture.md), and [risk policy](docs/risk-policy.md).

## Repository structure

```text
docs/              Architecture and future-phase placeholders
src/GoldGuard.mq5  Expert Advisor entry point
src/Core/           Configuration, logger, types, runtime state, broker environment
src/Market/         Read-only MarketData and BarManager
src/Risk/           RiskHistory, RiskGuards, PositionSizer, RiskManager
src/Filters/        SpreadFilter, SessionFilter, VolatilityFilter, FilterManager
src/Strategy/       StrategyMath, TrendDetector, PullbackDetector, StopPlanner, SignalEngine
src/Execution/      ExecutionValidator, TradeExecutor, ExecutionTracker
src/Analytics/      Reserved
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
            ├── StrategyMath.mqh
            ├── TrendDetector.mqh
            ├── PullbackDetector.mqh
            ├── StopPlanner.mqh
            └── SignalEngine.mqh
        └── Execution/
            ├── ExecutionValidator.mqh
            ├── TradeExecutor.mqh
            └── ExecutionTracker.mqh
```

In MetaTrader, use **File → Open Data Folder** to locate its `MQL5/Experts/` directory. Open `GoldGuard.mq5` in MetaEditor and press **F7** to compile. Check the compiler pane for errors and warnings. Refresh the Navigator in MetaTrader, then attach **GoldGuard** to any chart.

## Expected Phase 6 behavior

Initialization logs the Phase 1 environment report, then checks M15 and H1 timeseries synchronization and requests `InpHistoryBars` closed bars per timeframe (default 500, allowed 50–5000). Missing history leaves the EA attached; subsequent ticks retry without a blocking wait. Market data readiness is separate from environment readiness. `InpRequireDemoAccount` remains enabled by default. Each tick increments a counter and checks both timeframes for bar transitions; execution requires every later gate, an approved live signal, and explicit DEMO_LIVE mode.

Shift **0** is the current, forming candle. Shift **1** is the latest closed candle. `GGGetClosedBars` excludes shift 0 and returns valid closed `MqlRates` in **oldest → newest** order, so the last element is the latest closed candle. The manager primes current bar times on first successful load without emitting a new-bar event. Later opening-time changes emit one event per timeframe; debug logging shows the newly closed candle once.

With `InpEnableDebugLogs = true`, GoldGuard logs the latest closed M15 and H1 candles, current tick snapshot at startup, and new-bar events. Default logging avoids a message per tick.

The Risk Engine validates its seven conservative inputs, reads GoldGuard-owned deal history, tracks runtime equity drawdown, and reports its readiness. It sizes hypothetical BUY/SELL candidates with MetaTrader's read-only `OrderCalcProfit` estimate, broker volume rules, and a strict minimum-volume risk check. A rejected candidate carries an explicit reason. With debug logging enabled, the EA attempts one synthetic risk diagnostic using the latest closed M15 low and current ask when prerequisites are ready. This is **not a trading signal** and sends no order.

The Filter Engine validates its inputs and caches medians from closed M15 bars. The spread check compares live bid/ask spread against historical median × multiplier and, when configured, an absolute cap. The session check uses broker trading-session metadata and server time; no market hours are hardcoded. The volatility check compares the latest closed M15 true range with the median of preceding closed bars. Current conditions are checked periodically, while cached baselines refresh on a new M15 bar or history recovery. Debug mode adds one separate synthetic filter diagnostic. A filter PASS alone never sends an order.

Strategy V1 reads only closed H1/M15 bars and evaluates a live signal only on a new M15 bar. H1 EMA 50/200 and ATR 14 define trend; M15 EMA 20, ATR 14, pullback touch/depth, and a confirming candle define a setup. A five-bar swing and ATR buffer define the suggested stop; a default 2R target is recalculated from the final fresh entry for execution. A signal gets a fresh tick, fresh FilterManager decision, then RiskManager decision only after filter PASS. Approval enters the execution engine. It rechecks a fresh tick, filters, risk, broker capabilities, stop, and target before checking a request. Debug mode can show a separate one-time strategy snapshot that is never counted as a live signal.

`InpMagicNumber` identifies GoldGuard-owned position lifecycles, open positions, requests, and transaction logs. The magic number is authoritative; the short request comment is not.

## Current limitations

No position management or analytics are present. Execution-attempt memory is runtime-scoped and does not survive terminal or EA restart. Missing broker session metadata or insufficient closed-bar samples rejects current conditions. History ownership ambiguity fails closed. The drawdown high-water mark and loss latches are runtime-scoped and do not survive EA restart. `OrderCalcProfit` is an estimate; slippage, gaps, and future commissions can make realized loss larger. Strategy signals are not evidence of profitability. This phase is not production ready. Manual checks are described in [testing](docs/testing.md).

## Execution modes and initial test

- `GG_EXECUTION_DISABLED`: approved signals are logged; no `OrderCheck` or `OrderSend`.
- `GG_EXECUTION_CHECK_ONLY` (**default and recommended initial Phase 6 test mode**): builds a fully protected market request, runs `OrderCalcMargin` and `OrderCheck`, logs the result, and never sends. Wait for a natural Strategy V1 signal and verify that zero new positions appear.
- `GG_EXECUTION_DEMO_LIVE`: after all fresh gates and successful `OrderCheck`, calls synchronous `OrderSend` once, only when `ACCOUNT_TRADE_MODE_DEMO` is true at send time. Manually select this mode only after checking request diagnostics on a demo account. Setting `InpRequireDemoAccount=false` cannot enable real-account execution.

`InpMaxSignalAgeSeconds` defaults to 60 (allowed 1–300); `InpMaxDeviationPoints` defaults to 20 (allowed 0–1000) and applies to Instant/Request execution. A checked or sent signal is locked for the current EA run and never automatically retried, including after a timeout, rejection, or partial fill. The first request includes both the unchanged Strategy SL and a fresh, tick-aligned TP. Phase 7 will address position management.
