# Architecture

Phase 2 adds `BarManager` → `MarketData` → MQL5 timeseries APIs beneath the EA entry point. MarketData reads and validates `MqlRates`, current ticks, and synchronization state. BarManager owns separate M15 and H1 opening-time baselines, history readiness, and new-bar event counts. M15 is the future entry-data timeframe; H1 is the future context-data timeframe. These are explicit requests independent of the chart timeframe.

The current/forming bar is shift 0. The latest closed bar is shift 1. Historical closed-bar arrays exclude shift 0 and are indexed oldest to newest after explicit non-series indexing and chronological validation; gaps across market closures are allowed. A first successful read primes the baseline without emitting an event. Subsequent opening-time changes commit state once before any debug log, preventing duplicate events. Unsynchronized or incomplete history is retried on later ticks without blocking initialization. Data readiness requires both timeframes and remains distinct from Phase 1 environment readiness.

Broker contract specifications remain runtime-discovered and never hardcoded. Both readiness results are diagnostic only; no indicators, strategy, or trade execution exist. The demo-account safety gate remains enabled by default. Project semantic version is 0.3.0; `#property version` remains omitted before GoldGuard 1.0.

## Planned directional flow

```text
Market Data
    ↓
Strategy
    ↓
Signal
    ↓
Filters
    ↓
Risk Engine
    ↓
Execution
    ↓
Broker
```

This flow is a **future architecture**, not a Phase 2 implementation. Strategy modules must never directly execute trades; they will only create signals. Future risk modules must approve trades. Future execution modules will be the only modules allowed to communicate trading instructions to MetaTrader.
