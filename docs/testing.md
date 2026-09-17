# Testing

No Phase 8 runtime journal or Strategy Tester result is claimed here. Earlier sections document historical phase checks; use the Phase 8 procedure below for current behavior.

## Manual MT5 check

1. Compile `GoldGuard.mq5` in MetaEditor with **F7** and confirm **0 errors, 0 warnings**.
2. Open an MT5 **demo** account, select the broker's gold symbol, and open an **M15** chart.
3. Attach GoldGuard with `InpRequireDemoAccount = true`, `InpEnableDebugLogs = true`, and `InpHistoryBars = 500`.
4. Check startup logs for M15 and H1 synchronization, bars available, data readiness, and overall market-data readiness. History may initially be unavailable; keep the EA attached and allow ticks to arrive.
5. Compare the latest closed M15 and H1 bar time, open, high, low, and close against each timeframe's MT5 Data Window. Shift 0 is forming; compare with shift 1.
6. Keep the EA attached through the next M15 boundary. Check for exactly one `New M15 bar detected` log and one log of the newly closed M15 candle, despite repeated ticks.
7. If practical, keep it through an hourly boundary. Exactly one H1 event should appear; simultaneous M15 and H1 events are valid.
8. In the default CHECK_ONLY mode, confirm zero new GoldGuard orders and positions. Remove the EA and check deinitialization and event counts.

## Strategy Tester infrastructure check

Run GoldGuard in the MT5 Strategy Tester on historical data with debug logging enabled. Accelerate simulated time through multiple M15 and H1 boundaries. Confirm one event per timeframe per transition, no event on initial attachment, correct newly closed bars, and no trades in CHECK_ONLY mode. This is an infrastructure check, not a profitability backtest.

## Phase 3 risk checks

On a demo account, keep the default risk settings (0.25% per trade, 1% daily, 2.5% weekly, 5% runtime drawdown, two consecutive losses, three trades/day, and one open GoldGuard position) and enable debug logs. Confirm the Risk Engine report appears. When environment, history, and market data are ready, confirm the synthetic risk diagnostic runs once, reports its decision and reason, and creates **zero orders and positions**. A minimum-volume rejection on a small account is expected safe behavior.

For development or Strategy Tester validation of hypothetical requests, check:

- A valid BUY or SELL stop is sized with `OrderCalcProfit`; broker volume is rounded down and final estimated risk remains within budget.
- BUY stop at or above entry and SELL stop at or below entry are rejected. Off-grid prices and stops below broker minimum distance are rejected.
- Broker minimum volume exceeding the budget is rejected, never rounded upward.
- Invalid risk input ordering or hard caps leave Risk Engine Ready = NO and reject candidates.
- Daily and weekly realized-loss thresholds, runtime drawdown, consecutive completed-loss count, trades/day, and open GoldGuard position count each reject at their configured threshold.
- Missing or ambiguous history rejects candidates. Partial closes of one position ID count as one completed lifecycle.

The RiskGuards module includes a small pure guard-math self-check. Do not open losing live or demo trades to force guard tests or alter account balances. Strategy Tester is for stability and safety checks only; the default CHECK_ONLY mode executes no trades.

## Phase 4 safety filter checks

On a demo account, attach GoldGuard with default filter settings and debug logs enabled. Confirm the Safety Filters startup report shows current and median spread, broker session status, latest and median true range, current decision, and reason. Confirm the separate synthetic filter diagnostic appears once when prerequisites are ready, alongside the existing Phase 3 risk diagnostic if its prerequisites are also ready. A PASS must leave GoldGuard orders and positions at zero.

- **Normal spread:** During a broker session with enough positive closed-M15 spread samples, compare current spread with median × 2.0. A value within the adaptive limit should pass that check.
- **Absolute rejection:** Temporarily set `InpMaxSpreadPoints = 1` on a symbol whose actual spread exceeds one point. Expect `SPREAD_TOO_HIGH`; restore `0` afterward. Both the adaptive and absolute limits must pass when the latter is enabled.
- **Adaptive rejection:** Check that a live spread above median × configured multiplier rejects. Insufficient positive samples must return `SPREAD_DATA_UNAVAILABLE` rather than pass.
- **Sessions:** During an open broker session, expect Broker Session Open = YES. At a closed session, expect `MARKET_SESSION_CLOSED`. Missing broker schedule metadata must return `SESSION_DATA_UNAVAILABLE`. The internal interval check covers normal 09:00–17:00 and wrapped 22:00–02:00 cases. Do not alter the system clock.
- **Volatility:** With sufficient closed M15 history, latest TR / median prior TR within 3.0 passes; above 3.0 returns `VOLATILITY_TOO_HIGH`. Missing context or too few positive TR samples returns `VOLATILITY_DATA_UNAVAILABLE`. The newest closed bar must not contribute to its own baseline.
- **Configuration:** Set an enabled lookback below its minimum samples or a multiplier above 10.0. Expect Filter Engine Ready = NO and `INVALID_CONFIG`; restore defaults.

If Strategy Tester is available, run it in CHECK_ONLY mode to inspect filter state transitions, new-M15 baseline refresh, overnight and closed-session behavior, and **zero trades**. The checks assess infrastructure, not profitability.

## Phase 5 Strategy V1 checks

Use default configuration with `InpHistoryBars = 500`. Invalid parameter values or history shorter than the configured slow EMA plus 100 bars must leave Strategy Engine Ready = NO. The internal synthetic self-check covers EMA/SMA seeding, Wilder ATR, bullish/bearish/neutral trend classification, valid long/short pullbacks, excessive depth, weak body, failed long/short breakout, and outward tick alignment. It must pass before strategy readiness becomes YES.

For a manual check, compare H1 close-based EMA50/EMA200 and ATR14 on the latest **closed** candle with chart indicators that have sufficient warmup history. Initialization differences may cause small deviations. Compare the M15 EMA20 and ATR14 values aligned to both pullback and confirmation closed candles; confirm no shift-0 data affects a result.

In a Strategy Tester run with debug logs enabled, check a bullish and bearish H1 context and a neutral context. For long and short setups verify EMA touch, maximum pullback depth, confirmation direction, EMA reclaim, previous candle high/low break, and body ratio. Confirm the swing stop uses the latest configured number of closed M15 candles, adds the ATR buffer outward, and aligns to tick size. Check entry drift invalidation without moving the stop.

Confirm one live evaluation per new M15 event and no duplicate signal on repeated ticks. The one-time startup snapshot is explicitly non-actionable and does not increment live counters. At an hourly boundary, H1 state must refresh before M15 strategy evaluation. Test filter rejection, risk rejection, and risk approval paths; a risk evaluation must occur only after a fresh filter PASS. An approved signal must log direction, entry reference, stop, 2R target, and RiskManager volume. In CHECK_ONLY mode, verify OrderCheck diagnostics, **ORDER NOT SENT**, and zero GoldGuard positions. Do not use an optimizer or infer profitability from these infrastructure checks.

## Phase 6 execution checks

Start on an MT5 demo account with `InpExecutionMode=GG_EXECUTION_CHECK_ONLY` (the default). Wait for a naturally occurring Strategy V1 signal; do not weaken the strategy or inject a synthetic trade signal. A fully approved signal should show a fresh filter and risk PASS, a selected filling policy, `OrderCheck` diagnostics, `EXECUTION CHECK PASSED`, and `ORDER NOT SENT`. Confirm zero new positions. OrderCheck passing is only a preflight result; it does not guarantee execution.

Check the following on a test account or with the module's deterministic self-checks where practical:

- Invalid execution mode, signal age outside 1–300 seconds, or deviation outside 0–1000 points leaves Execution Engine Ready = NO. Signal age over the configured maximum rejects before OrderCheck.
- DEMO_LIVE + REAL or CONTEST fails the hard demo gate, including with `InpRequireDemoAccount=false`; never test by sending on a funded account.
- The same symbol, magic, signal bar, and direction is checked/sent at most once per EA run. Failure, requote, timeout, or partial fill never retries automatically. The lock is runtime-scoped and is lost on restart.
- An invalid or changed bid/ask/time/time_msc rejects. A fresh filter failure logs the exact filter reason. A fresh RiskManager rejection logs the exact risk reason; approved final volume must equal its latest result. Existing positions, loss guards, and count limits remain authoritative.
- Missing market-order, SL, or TP capability; disabled/close-only/wrong-direction trade mode; unsupported filling; off-grid or incorrectly sided SL/TP; and stops/freeze-distance violations all reject. Strategy SL must stay unchanged. TP must use the final entry and configured R, aligned outward to tick size.
- Filling self-check covers Market FOK, IOC, no eligible fill, and FOK priority; Exchange FOK, IOC, and RETURN fallback. Instant/Request use FOK. Market never uses RETURN.
- `OrderCalcMargin` failure and `OrderCheck` false/nonzero retcode prevent `OrderSend`. CHECK_ONLY must never call `OrderSend`. `OrderSend()==true` does not prove completion; inspect server retcode. DONE, DONE_PARTIAL, PLACED, and rejection/error paths must log distinct outcomes. A partial fill never triggers a remainder request.
- `OnTradeTransaction` should log only GoldGuard magic-related request/deal events and must not trigger a retry or position action.

Only after a successful CHECK_ONLY observation, manually switch to `GG_EXECUTION_DEMO_LIVE` on a demo account and wait for a natural signal. Verify one send attempt, initial SL and TP, magic number, RiskManager volume, valid fill policy, and recorded retcode. Run Strategy Tester on historical gold data in CHECK_ONLY and, where supported, demo-like execution modes; check one attempt per signal and no duplicates. No Phase 6 live runtime or Strategy Tester result is claimed until those runs are actually performed.

## Phase 7 position-management checks

Start on a demo account in default `GG_EXECUTION_CHECK_ONLY`, enabling one feature at a time. First use `InpBreakEvenEnabled=true`, `InpTrailingStopEnabled=false`; the defaults for both remain false. Wait for a naturally profitable GoldGuard-owned position or use historical Strategy Tester data. Do not force prices or weaken Strategy V1.

- **Ownership and tickets:** With multiple positions, verify only positions whose `POSITION_MAGIC` matches are discovered. In hedging, each current ticket is handled separately; in netting, `POSITION_IDENTIFIER` remains the lifecycle key. Other EA and manual positions are untouched.
- **Recovery:** Detach and reattach with an open GoldGuard demo position. Verify `HistorySelectByPosition(identifier)` finds the original opening order and entry deal(s), original SL/TP and fixed risk distance. Missing/ambiguous history or a changed entry price yields `LIMITED` and no R-based request. A missing current SL emits `CRITICAL` and is neither guessed nor closed.
- **Math:** The pure self-check covers BUY 100/90 to bid 110 = 1R, SELL 100/110 to ask 90 = 1R, and skipping BUY 105→103 and SELL 95→97. Check break-even trigger/offset and BUY downward versus SELL upward tick alignment.
- **Trailing:** With trailing enabled, check start R, latest closed M15 ATR, configured swing and buffer, and exactly one structural calculation per new closed M15 bar. Verify no forming candle contributes. When BE and trailing both qualify, the safer SL wins and only one request is checked.
- **Broker checks:** Inspect fresh tick, tick-size alignment, stop and freeze distances, correct market side, and current SL/TP re-selection. `OrderCheck` false or nonzero retcode must prevent send. The SLTP request must contain the explicit current position ticket, proposed safer SL, and unchanged current TP.
- **Modes:** DISABLED monitors only; CHECK_ONLY logs a passing SLTP check with `ORDER NOT SENT`; DEMO_LIVE can modify only on a demo account. A real/contest account remains read-only even with `InpRequireDemoAccount=false`. Inspect server retcode and refreshed `POSITION_SL`/`POSITION_TP` after a confirmed modification.
- **Duplicates and exits:** An identical desired SL must not be checked or sent repeatedly. Failure or timeout never immediately retries that SL. On natural position disappearance, verify a closing deal and descriptive `DEAL_REASON` are logged; no replacement entry, manual close, partial close, or volume change is performed.

Only after CHECK_ONLY diagnostics are reviewed, manually select DEMO_LIVE on a demo account. In Strategy Tester, validate discovery, restart recovery where supported, current R, BE one-way behavior, closed-bar trailing, TP preservation, stop safety, and no duplicate modifications. No such runtime or tester outcome has been observed for this code change yet.

## Phase 8 analytics checks

Start in default `GG_EXECUTION_CHECK_ONLY`. Confirm startup shows independent analytics, event-journal, trade-journal, and metrics health. In the terminal or tester MQL5 `Files/GoldGuard/journal` sandbox, inspect the two session CSV files: unique sanitized session name, one header, schema version 1, consistent column counts, parseable numeric/timestamp fields, and broker comments confined to one sanitized note field. No account login or credentials should appear. File-open/write failure must leave Strategy, Filter, Risk, Execution, and PositionManager outcomes unchanged.

- `GG_JOURNAL_DISABLED` creates no journal files; metrics can remain enabled. `SIGNALS_AND_TRADES` records important lifecycle events without every no-signal M15 evaluation. `FULL_RESEARCH` adds one `STRATEGY_EVALUATION` per live new-M15 evaluation, including trend, EMA, ATR, pullback, confirmation, and reason diagnostics. The startup debug snapshot is not a live signal.
- Strategy Tester journaling follows `InpJournalInStrategyTester`; optimization journaling defaults off. Verify no file flood in optimization. Event rows drain on timer; full history is not scanned every tick.
- Compare a signal's fresh Filter and Risk rows with human logs, including exact rejection reason and final Risk volume. Check execution rows distinguish OrderCheck reached, CHECK_ONLY no-send, and server result. For an owned position verify opening/recovery, checked or confirmed SL changes, and authoritative close observation.
- With a naturally completed GoldGuard lifecycle, confirm exactly one trade row for its `DEAL_POSITION_ID`. A partial manual exit must not finalize it; a later manual full close must include all entry/exit trading deal profit, commission, swap, and fee. Verify volume-weighted entry and exit prices, original opening SL/TP, and latest close reason (with `MIXED_LATEST_` when reasons differ). Unrelated manual/other-EA trades and non-trading account operations must be absent.
- The deterministic self-check uses +10, −5, +7, −2 for wins/losses, net 10, gross profit 17, gross loss 7, profit factor 17/7, average trade 2.5, and one-trade win/loss streaks. A separate 0→10→5→12→4 realized curve has maximum money drawdown 8. Check N/A validity when no loss, win, or R sample exists.
- Compare historical trade count, net result, costs, and classification with MetaTrader history or Strategy Tester where available. Win rate includes breakevens in its denominator. Average loss is negative. R equals net result divided by original risk money from the opening stop; never use the moved/current stop. If opening risk or historical account-currency valuation is unreliable, require `r_available=NO`.
- With `InpAnalyticsHistoryDays=0`, inspect all practically available completed owned history. With a positive range, include only lifecycles closed in the last N server days while retaining older opening evidence. Confirm full-history refresh at startup, after a completed close, and shutdown only. Runtime funnel rates must be labeled CURRENT SESSION and historical metrics SELECTED HISTORICAL GOLDGUARD TRADES.

Use Strategy Tester if a suitable local data/account setup is available. Compare GoldGuard completed-trade metrics with tester reports and investigate any material discrepancy. Do not optimize trading parameters or infer future profitability from the descriptive report.
