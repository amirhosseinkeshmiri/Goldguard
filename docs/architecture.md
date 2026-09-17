# Architecture

Phase 0 implements only the EA entry point and `Core` modules for metadata, logging, and in-memory runtime state. `OnInit`, `OnTick`, and `OnDeinit` are the only lifecycle handlers. No other source directory contains active code.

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

This flow is a **future architecture**, not a Phase 0 implementation. Strategy modules must never directly execute trades; they will only create signals. Future risk modules must approve trades. Future execution modules will be the only modules allowed to communicate trading instructions to MetaTrader.
