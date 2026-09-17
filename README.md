# GoldGuard

GoldGuard is a modular MetaTrader 5 Expert Advisor project intended to research and eventually execute conservative algorithmic trading strategies with strong risk controls.

**Phase 0 DOES NOT TRADE.** The current EA only logs lifecycle events and counts received ticks in memory.

- Project version: **0.1.0** (the MQL5 file uses two-part version `0.1`)
- Current phase: **0 — project bootstrap and EA skeleton**
- Status: foundation for research; no strategy, risk controls, or execution have been implemented

## Architecture

`src/GoldGuard.mq5` owns the EA lifecycle. `src/Core/` contains small configuration, logging, type, and runtime state modules. The other source directories reserve space for future work and contain no implementation. See [architecture](docs/architecture.md) for the planned dependency flow.

## Repository structure

```text
docs/              Architecture and future-phase placeholders
src/GoldGuard.mq5  Expert Advisor entry point
src/Core/           Phase 0 configuration, logger, types, runtime state
src/Market/         Reserved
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
            ├── Config.mqh
            ├── Types.mqh
            ├── Logger.mqh
            └── RuntimeState.mqh
```

In MetaTrader, use **File → Open Data Folder** to locate its `MQL5/Experts/` directory. Open `GoldGuard.mq5` in MetaEditor and press **F7** to compile. Check the compiler pane for errors and warnings. Refresh the Navigator in MetaTrader, then attach **GoldGuard** to any chart.

## Expected Phase 0 behavior

Initialization logs the EA name, semantic version, chart symbol and timeframe, configured Magic Number, and the absence of trading functionality. Each tick increments an in-memory counter without placing or managing orders. Removing the EA logs the deinitialization reason and tick count. Debug logging is controlled by `InpEnableDebugLogs`; the default behavior does not log every tick.

`InpMagicNumber` is metadata only in this phase. It has no connection to orders or positions.

## Current limitations

No trading strategy, indicators, filters, risk policy, execution, backtesting system, or analytics are present. This phase is not production ready, and no performance or risk claims are made. Manual compilation and runtime checks are described in [testing](docs/testing.md).
