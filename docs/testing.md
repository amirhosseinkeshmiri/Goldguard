# Testing

No performance backtest results exist. Phase 2 tests validate only market-data infrastructure.

## Manual MT5 check

1. Compile `GoldGuard.mq5` in MetaEditor with **F7** and confirm **0 errors, 0 warnings**.
2. Open an MT5 **demo** account, select the broker's gold symbol, and open an **M15** chart.
3. Attach GoldGuard with `InpRequireDemoAccount = true`, `InpEnableDebugLogs = true`, and `InpHistoryBars = 500`.
4. Check startup logs for M15 and H1 synchronization, bars available, data readiness, and overall market-data readiness. History may initially be unavailable; keep the EA attached and allow ticks to arrive.
5. Compare the latest closed M15 and H1 bar time, open, high, low, and close against each timeframe's MT5 Data Window. Shift 0 is forming; compare with shift 1.
6. Keep the EA attached through the next M15 boundary. Check for exactly one `New M15 bar detected` log and one log of the newly closed M15 candle, despite repeated ticks.
7. If practical, keep it through an hourly boundary. Exactly one H1 event should appear; simultaneous M15 and H1 events are valid.
8. Confirm zero GoldGuard orders and positions. Remove the EA and check deinitialization and event counts.

## Strategy Tester infrastructure check

Run GoldGuard in the MT5 Strategy Tester on historical data with debug logging enabled. Accelerate simulated time through multiple M15 and H1 boundaries. Confirm one event per timeframe per transition, no event on initial attachment, correct newly closed bars, and no trades. This is an infrastructure check, not a profitability backtest.
