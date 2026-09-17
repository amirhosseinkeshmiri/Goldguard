# GoldGuard

GoldGuard is a modular MetaTrader 5 Expert Advisor project intended to research and eventually execute conservative algorithmic trading strategies with strong risk controls.

**Phase 4 DOES NOT TRADE.** The EA reports broker and account capabilities, reads M15/H1 market data, evaluates hypothetical risk candidates, and checks current market safety conditions. It has no strategy, indicators, or order execution.

- Project semantic version: **0.5.0**. `#property version` remains omitted until 1.0 to avoid MetaEditor's Market-format warning for pre-1.0 versions.
- Current phase: **4 — read-only Safety Filters**
- Status: research infrastructure; no strategy or execution has been implemented

## Architecture

`src/GoldGuard.mq5` owns the EA lifecycle. `src/Core/` contains configuration, logging, runtime state, and read-only broker environment discovery. `src/Market/` handles M15/H1 data. `src/Risk/` evaluates GoldGuard-owned history, guards, and broker-valid volume. `src/Filters/` checks adaptive spread, broker trading sessions, and abnormal closed-bar volatility. Broker contract specifications are discovered at runtime; none are hardcoded. See [architecture](docs/architecture.md) and [risk policy](docs/risk-policy.md).

## Repository structure

```text
docs/              Architecture and future-phase placeholders
src/GoldGuard.mq5  Expert Advisor entry point
src/Core/           Configuration, logger, types, runtime state, broker environment
src/Market/         Read-only MarketData and BarManager
src/Risk/           RiskHistory, RiskGuards, PositionSizer, RiskManager
src/Filters/        SpreadFilter, SessionFilter, VolatilityFilter, FilterManager
src/Strategy/       Reserved
src/Execution/      Reserved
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
        └── Core/
            ├── BrokerEnvironment.mqh
            ├── Config.mqh
            ├── Types.mqh
            ├── Logger.mqh
            └── RuntimeState.mqh
        └── Market/
            ├── MarketData.mqh
            └── BarManager.mqh
        ├── Risk/
            ├── RiskHistory.mqh
            ├── RiskGuards.mqh
            ├── PositionSizer.mqh
            └── RiskManager.mqh
        └── Filters/
            ├── SpreadFilter.mqh
            ├── SessionFilter.mqh
            ├── VolatilityFilter.mqh
            └── FilterManager.mqh
```

In MetaTrader, use **File → Open Data Folder** to locate its `MQL5/Experts/` directory. Open `GoldGuard.mq5` in MetaEditor and press **F7** to compile. Check the compiler pane for errors and warnings. Refresh the Navigator in MetaTrader, then attach **GoldGuard** to any chart.

## Expected Phase 4 behavior

Initialization logs the Phase 1 environment report, then checks M15 and H1 timeseries synchronization and requests `InpHistoryBars` closed bars per timeframe (default 500, allowed 50–5000). Missing history leaves the EA attached; subsequent ticks retry without a blocking wait. Market data readiness is separate from environment readiness. `InpRequireDemoAccount` remains enabled by default. Each tick increments a counter and checks both timeframes for bar transitions; neither readiness result enables trading.

Shift **0** is the current, forming candle. Shift **1** is the latest closed candle. `GGGetClosedBars` excludes shift 0 and returns valid closed `MqlRates` in **oldest → newest** order, so the last element is the latest closed candle. The manager primes current bar times on first successful load without emitting a new-bar event. Later opening-time changes emit one event per timeframe; debug logging shows the newly closed candle once.

With `InpEnableDebugLogs = true`, GoldGuard logs the latest closed M15 and H1 candles, current tick snapshot at startup, and new-bar events. Default logging avoids a message per tick.

The Risk Engine validates its seven conservative inputs, reads GoldGuard-owned deal history, tracks runtime equity drawdown, and reports its readiness. It sizes hypothetical BUY/SELL candidates with MetaTrader's read-only `OrderCalcProfit` estimate, broker volume rules, and a strict minimum-volume risk check. A rejected candidate carries an explicit reason. With debug logging enabled, the EA attempts one synthetic risk diagnostic using the latest closed M15 low and current ask when prerequisites are ready. This is **not a trading signal** and sends no order.

The Filter Engine validates its inputs and caches medians from closed M15 bars. The spread check compares live bid/ask spread against historical median × multiplier and, when configured, an absolute cap. The session check uses broker trading-session metadata and server time; no market hours are hardcoded. The volatility check compares the latest closed M15 true range with the median of preceding closed bars. Current conditions are checked periodically, while cached baselines refresh on a new M15 bar or history recovery. Debug mode adds one separate synthetic filter diagnostic. A filter PASS never sends an order.

`InpMagicNumber` identifies GoldGuard-owned position lifecycles and open positions for account-wide risk guards. It is never used to submit an order.

## Current limitations

No trading strategy, indicators, execution, or analytics are present. Missing broker session metadata or insufficient closed-bar samples rejects current conditions. History ownership ambiguity fails closed. The drawdown high-water mark and loss latches are runtime-scoped and do not survive EA restart. `OrderCalcProfit` is an estimate; slippage, gaps, and future commissions can make realized loss larger. This phase is not production ready, and no performance or risk claims are made. Manual infrastructure checks are described in [testing](docs/testing.md).
