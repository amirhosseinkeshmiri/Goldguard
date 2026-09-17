# GoldGuard

GoldGuard is a modular MetaTrader 5 Expert Advisor project intended to research and eventually execute conservative algorithmic trading strategies with strong risk controls.

**Phase 2 DOES NOT TRADE.** The EA reports broker and account capabilities and reads M15 and H1 market data. It has no indicators or strategy.

- Project semantic version: **0.3.0**. `#property version` remains omitted until 1.0 to avoid MetaEditor's Market-format warning for pre-1.0 versions.
- Current phase: **2 — market data engine and candle synchronization**
- Status: foundation for research; no strategy, risk controls, or execution have been implemented

## Architecture

`src/GoldGuard.mq5` owns the EA lifecycle. `src/Core/` contains configuration, logging, runtime state, and read-only broker environment discovery. `src/Market/MarketData.mqh` validates read-only timeseries results; `src/Market/BarManager.mqh` tracks M15 and H1 independently. Broker contract specifications are discovered from the attached chart symbol at runtime; none are hardcoded. See [architecture](docs/architecture.md) for the dependency flow.

## Repository structure

```text
docs/              Architecture and future-phase placeholders
src/GoldGuard.mq5  Expert Advisor entry point
src/Core/           Configuration, logger, types, runtime state, broker environment
src/Market/         Read-only MarketData and BarManager
src/Strategy/       Reserved
src/Risk/           Reserved
src/Filters/        Reserved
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
```

In MetaTrader, use **File → Open Data Folder** to locate its `MQL5/Experts/` directory. Open `GoldGuard.mq5` in MetaEditor and press **F7** to compile. Check the compiler pane for errors and warnings. Refresh the Navigator in MetaTrader, then attach **GoldGuard** to any chart.

## Expected Phase 2 behavior

Initialization logs the Phase 1 environment report, then checks M15 and H1 timeseries synchronization and requests `InpHistoryBars` closed bars per timeframe (default 500, allowed 50–5000). Missing history leaves the EA attached; subsequent ticks retry without a blocking wait. Market data readiness is separate from environment readiness. `InpRequireDemoAccount` remains enabled by default. Each tick increments a counter and checks both timeframes for bar transitions; neither readiness result enables trading.

Shift **0** is the current, forming candle. Shift **1** is the latest closed candle. `GGGetClosedBars` excludes shift 0 and returns valid closed `MqlRates` in **oldest → newest** order, so the last element is the latest closed candle. The manager primes current bar times on first successful load without emitting a new-bar event. Later opening-time changes emit one event per timeframe; debug logging shows the newly closed candle once.

With `InpEnableDebugLogs = true`, GoldGuard logs the latest closed M15 and H1 candles, current tick snapshot at startup, and new-bar events. Default logging avoids a message per tick.

`InpMagicNumber` is metadata only in this phase. It has no connection to orders or positions.

## Current limitations

No trading strategy, indicators, filters, risk policy, execution, or analytics are present. The environment report is taken only at startup and may change later. This phase is not production ready, and no performance or risk claims are made. Manual infrastructure checks are described in [testing](docs/testing.md).
