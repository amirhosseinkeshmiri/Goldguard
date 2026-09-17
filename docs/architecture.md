# Architecture

Phase 4 adds read-only Safety Filters alongside the non-executing Risk Engine. MarketData reads and validates `MqlRates`, current ticks, and synchronization state. BarManager owns separate M15 and H1 opening-time baselines, history readiness, and new-bar event counts.

```text
Future Strategy → Hypothetical Risk Candidate → RiskManager → Risk Decision
                                              ├── RiskHistory
                                              ├── RiskGuards
                                              └── PositionSizer
```

RiskManager is the single decision entry point. RiskHistory reconstructs GoldGuard-owned position lifecycles from entry magic and `DEAL_POSITION_ID`, including manual exits, while excluding unrelated account operations. RiskGuards owns loss, drawdown, and count checks. PositionSizer validates broker prices and volume and uses read-only `OrderCalcProfit` to estimate stop loss. Mixed or incomplete ownership fails closed. History is refreshed periodically and before a hypothetical decision.

```text
FilterManager
├── SpreadFilter
├── SessionFilter
└── VolatilityFilter
```

FilterManager is the future Strategy's market-condition decision entry point. Spread and volatility medians use closed M15 bars and refresh on BarManager's new-M15 event or history recovery. The live spread and broker trading session are checked independently of candle transitions. Filter Engine Ready describes usable configuration/data; Current Conditions PASS describes the latest evaluation. A wide spread rejects current conditions without breaking the engine.

The current/forming bar is shift 0. The latest closed bar is shift 1. Historical closed-bar arrays exclude shift 0 and are indexed oldest to newest after explicit non-series indexing and chronological validation; gaps across market closures are allowed. A first successful read primes the baseline without emitting an event. Subsequent opening-time changes commit state once before any debug log, preventing duplicate events. Unsynchronized or incomplete history is retried on later ticks without blocking initialization. Data readiness requires both timeframes and remains distinct from Phase 1 environment readiness.

Broker contract specifications remain runtime-discovered and never hardcoded. Environment, market-data, risk, and filter readiness are distinct diagnostics. No indicators, strategy, or trade execution exist. The demo-account safety gate remains enabled by default. Project semantic version is 0.5.0; `#property version` remains omitted before GoldGuard 1.0.

## Planned directional flow

```text
Market Data
    ↓
Future Strategy
    ↓
Future Signal
    ↓
Safety Filters
    ↓
Risk Manager
    ↓
Future Execution
```

The strategy, signal, and execution boxes are future architecture. A future signal must call `GGEvaluateCurrentConditions`; only a PASS proceeds to `GGEvaluateRisk`, and only an APPROVED risk decision could proceed to future Execution. These calls are not connected in Phase 4. A filter PASS and risk approval produce data only and cannot submit an order.

The session filter enumerates broker-defined trading intervals for the current server day and checks previous-day intervals that wrap past midnight. A broker interval of 00:00–00:00 is interpreted as a full-day session; any other equal start/end is ambiguous and rejected. Without reliable schedule metadata, it fails closed. The volatility cache requests N+2 closed M15 bars: the oldest supplies previous close, the next N supply baseline true ranges, and the newest supplies the latest true range. The newest bar is never included in its own median.
