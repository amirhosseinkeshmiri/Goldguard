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

## Phase 3 risk checks

On a demo account, keep the default risk settings (0.25% per trade, 1% daily, 2.5% weekly, 5% runtime drawdown, two consecutive losses, three trades/day, and one open GoldGuard position) and enable debug logs. Confirm the Risk Engine report appears. When environment, history, and market data are ready, confirm the synthetic risk diagnostic runs once, reports its decision and reason, and creates **zero orders and positions**. A minimum-volume rejection on a small account is expected safe behavior.

For development or Strategy Tester validation of hypothetical requests, check:

- A valid BUY or SELL stop is sized with `OrderCalcProfit`; broker volume is rounded down and final estimated risk remains within budget.
- BUY stop at or above entry and SELL stop at or below entry are rejected. Off-grid prices and stops below broker minimum distance are rejected.
- Broker minimum volume exceeding the budget is rejected, never rounded upward.
- Invalid risk input ordering or hard caps leave Risk Engine Ready = NO and reject candidates.
- Daily and weekly realized-loss thresholds, runtime drawdown, consecutive completed-loss count, trades/day, and open GoldGuard position count each reject at their configured threshold.
- Missing or ambiguous history rejects candidates. Partial closes of one position ID count as one completed lifecycle.

The RiskGuards module includes a small pure guard-math self-check. Do not open losing live or demo trades to force guard tests or alter account balances. Strategy Tester is for stability and safety checks only; GoldGuard executes no trades.

## Phase 4 safety filter checks

On a demo account, attach GoldGuard with default filter settings and debug logs enabled. Confirm the Safety Filters startup report shows current and median spread, broker session status, latest and median true range, current decision, and reason. Confirm the separate synthetic filter diagnostic appears once when prerequisites are ready, alongside the existing Phase 3 risk diagnostic if its prerequisites are also ready. A PASS must leave GoldGuard orders and positions at zero.

- **Normal spread:** During a broker session with enough positive closed-M15 spread samples, compare current spread with median × 2.0. A value within the adaptive limit should pass that check.
- **Absolute rejection:** Temporarily set `InpMaxSpreadPoints = 1` on a symbol whose actual spread exceeds one point. Expect `SPREAD_TOO_HIGH`; restore `0` afterward. Both the adaptive and absolute limits must pass when the latter is enabled.
- **Adaptive rejection:** Check that a live spread above median × configured multiplier rejects. Insufficient positive samples must return `SPREAD_DATA_UNAVAILABLE` rather than pass.
- **Sessions:** During an open broker session, expect Broker Session Open = YES. At a closed session, expect `MARKET_SESSION_CLOSED`. Missing broker schedule metadata must return `SESSION_DATA_UNAVAILABLE`. The internal interval check covers normal 09:00–17:00 and wrapped 22:00–02:00 cases. Do not alter the system clock.
- **Volatility:** With sufficient closed M15 history, latest TR / median prior TR within 3.0 passes; above 3.0 returns `VOLATILITY_TOO_HIGH`. Missing context or too few positive TR samples returns `VOLATILITY_DATA_UNAVAILABLE`. The newest closed bar must not contribute to its own baseline.
- **Configuration:** Set an enabled lookback below its minimum samples or a multiplier above 10.0. Expect Filter Engine Ready = NO and `INVALID_CONFIG`; restore defaults.

If Strategy Tester is available, run it to inspect filter state transitions, new-M15 baseline refresh, overnight and closed-session behavior, and **zero trades**. The checks assess infrastructure, not profitability.
