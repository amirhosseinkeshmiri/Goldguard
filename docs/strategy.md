# Trend Pullback Strategy V1 (Phase 5)

GoldGuard 0.8.0 retains the Phase 5 closed-bar Strategy V1 rules. Protected market entry remains demo-only in DEMO_LIVE mode; Phase 7 can optionally tighten the stop on owned positions without changing signal generation. All trend, pullback, confirmation, ATR, and swing calculations use validated **closed** `MqlRates` in oldest-to-newest order. The visible chart timeframe is irrelevant. A live strategy evaluation occurs only after BarManager reports a new M15 candle; each newly closed M15 bar is evaluated once. A separate one-time debug snapshot is not an actionable signal and does not affect counters.

## Inputs and history

Defaults are H1 EMA 50/200 and ATR 14, minimum EMA separation 0.10 H1 ATR, M15 EMA 20 and ATR 14, maximum pullback depth 0.75 M15 ATR, minimum confirmation body ratio 0.35, swing lookback 5 closed M15 bars, stop buffer 0.25 M15 ATR, and research target 2.0R. Invalid settings fail closed. EMA/ATR periods and other values have hard bounds; the code does not optimize or clamp them.

The required H1 history is `max(slow EMA period + 100, H1 ATR period + 2)`. The required M15 history is `max(pullback EMA period + 100, M15 ATR period + 3, swing lookback + 2)`. `InpHistoryBars` must cover both. The default 500 bars does. A shorter request reports `INSUFFICIENT_STRATEGY_HISTORY`.

EMA uses **closed candle close** and `alpha = 2 / (period + 1)`. It seeds from the SMA of the first `period` closes in the requested history, then recursively processes later closes. ATR uses True Range `max(high-low, |high-previous close|, |low-previous close|)`. Wilder ATR seeds from the average of the first `period` TRs, starting at bar index 1 so index 0 supplies previous close. Later ATR values use `(previous ATR × (period-1) + current TR) / period`. No MetaTrader indicator handles are used. Initialization history may cause small differences from a chart indicator computed from a longer history.

## H1 Trend

The latest closed H1 candle defines context. Bullish requires **all**: close > fast EMA, fast EMA > slow EMA, current fast EMA > previous fast EMA, and `(fast EMA - slow EMA) >= minimum separation × H1 ATR`.

Bearish is the mirror: close < fast EMA, fast EMA < slow EMA, current fast EMA < previous fast EMA, and `(slow EMA - fast EMA) >= minimum separation × H1 ATR`. Otherwise trend is NONE and no signal is emitted. H1 ATR must be positive.

## M15 Pullback

At a new M15 bar, the previous closed candle is the pullback candle and the latest closed candle is the confirmation candle. EMA and ATR are aligned to each respective candle.

With a bullish H1 trend, the pullback must touch or pierce its EMA (`low <= pullback EMA`) and close no lower than `pullback EMA - maximum depth × pullback ATR`.

With a bearish H1 trend, the pullback must touch or pierce its EMA (`high >= pullback EMA`) and close no higher than `pullback EMA + maximum depth × pullback ATR`.

## Confirmation

Long confirmation requires **all**: close > open, close > confirmation EMA, close > pullback high, and `abs(close-open)/(high-low) >= minimum body ratio` with positive candle range.

Short confirmation mirrors this: close < open, close < confirmation EMA, close < pullback low, and the same body-ratio requirement. Failed conditions return a specific no-signal reason. No forming candle contributes to these tests.

## Stop

For a long setup, the swing low is the minimum low of the latest `InpSwingLookbackBars` closed M15 candles, including pullback and confirmation. Raw stop = swing low − stop-buffer multiplier × latest closed M15 ATR. It is aligned **downward** to the broker tick grid.

For a short setup, swing high is the maximum high over the same bars. Raw stop = swing high + buffer × latest ATR. It is aligned **upward**. A nonpositive or incorrectly sided stop invalidates the setup. Stop distance and its ATR ratio are available for diagnostics. No arbitrary fixed-price stop limit is imposed.

## Initial Target

Only after a signal exists, the EA reads a fresh tick: ask for long, bid for short. If price drift puts the planned stop on the wrong side, the signal is discarded without moving the stop. A research target is `entry + 2 × (entry-stop)` for long or `entry - 2 × (stop-entry)` for short, using the configured risk/reward and tick alignment away from entry. Phase 6 recalculates this target from the final fresh entry and includes it as mandatory Take Profit on any demo order.

## Pipeline

```text
Closed-bar Strategy signal
→ fresh current-condition FilterManager evaluation
→ only on PASS, fresh RiskManager evaluation
→ execution validation with another fresh tick and fresh filter/risk decisions
→ OrderCheck; optional one-time demo OrderSend
```

Spread, broker sessions, and abnormal-volatility safety belong to FilterManager. Volume and monetary risk belong to RiskManager. A fully approved signal is logged with entry reference, stop, suggested target, RiskManager volume, and estimated loss. In CHECK_ONLY it checks but never sends; in DEMO_LIVE it may place a protected demo market order after all gates pass. No profitability or performance conclusion follows from a signal.
