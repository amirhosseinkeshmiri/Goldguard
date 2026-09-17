# GoldGuard

GoldGuard is a modular MetaTrader 5 Expert Advisor project intended to research and eventually execute conservative algorithmic trading strategies with strong risk controls.

**Phase 1 DOES NOT TRADE.** The current EA logs lifecycle events, counts ticks in memory, and reports broker and account capabilities.

- Project semantic version: **0.2.0**. `#property version` is intentionally omitted until 1.0 to avoid MetaEditor's Market-format warning for pre-1.0 versions.
- Current phase: **1 — runtime environment discovery and validation**
- Status: foundation for research; no strategy, risk controls, or execution have been implemented

## Architecture

`src/GoldGuard.mq5` owns the EA lifecycle. `src/Core/` contains configuration, logging, runtime state, and a read-only broker environment module. Broker contract specifications are discovered from the attached chart symbol at runtime; none are hardcoded. The other source directories reserve space for future work and contain no implementation. See [architecture](docs/architecture.md) for the planned dependency flow.

## Repository structure

```text
docs/              Architecture and future-phase placeholders
src/GoldGuard.mq5  Expert Advisor entry point
src/Core/           Configuration, logger, types, runtime state, broker environment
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
            ├── BrokerEnvironment.mqh
            ├── Config.mqh
            ├── Types.mqh
            ├── Logger.mqh
            └── RuntimeState.mqh
```

In MetaTrader, use **File → Open Data Folder** to locate its `MQL5/Experts/` directory. Open `GoldGuard.mq5` in MetaEditor and press **F7** to compile. Check the compiler pane for errors and warnings. Refresh the Navigator in MetaTrader, then attach **GoldGuard** to any chart.

## Expected Phase 1 behavior

Initialization logs the EA name, semantic version, chart symbol and timeframe, configured Magic Number, and a grouped read-only symbol, account, permission, and safety report. It reports whether the startup environment appears ready for future automated trading. This is a diagnostic snapshot only; Phase 1 contains no trade execution capability. `InpRequireDemoAccount` defaults to `true`, so a real account reports NOT READY while the EA remains attached. Each tick increments an in-memory counter without placing or managing orders. Removing the EA logs the deinitialization reason and tick count. Debug logging is controlled by `InpEnableDebugLogs`; the default behavior does not log every tick.

`InpMagicNumber` is metadata only in this phase. It has no connection to orders or positions.

## Current limitations

No trading strategy, indicators, filters, risk policy, execution, backtesting system, or analytics are present. The environment report is taken only at startup and may change later. This phase is not production ready, and no performance or risk claims are made. Manual compilation and runtime checks are described in [testing](docs/testing.md).
