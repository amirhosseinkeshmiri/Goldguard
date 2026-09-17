# Architecture

Phase 1 extends the EA entry point and `Core` modules with read-only broker environment discovery. `OnInit` reads chart symbol, account, terminal, and program properties through MQL5 APIs and logs a startup readiness assessment. Broker contract specifications are never hardcoded. Readiness is diagnostic only; no trades can occur. The demo-account safety gate is enabled by default. Project semantic version is 0.2.0, while `#property version` is intentionally omitted before GoldGuard 1.0 to keep compiler output clean. `OnTick` still only counts ticks. No other source directory contains active code.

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

This flow is a **future architecture**, not a Phase 1 implementation. Strategy modules must never directly execute trades; they will only create signals. Future risk modules must approve trades. Future execution modules will be the only modules allowed to communicate trading instructions to MetaTrader.
