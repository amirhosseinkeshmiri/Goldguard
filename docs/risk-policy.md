# Risk policy

GoldGuard Phase 3 evaluates hypothetical requests and **cannot trade**. Defaults:

| Guard | Default |
| --- | ---: |
| Risk per trade | 0.25% of current equity |
| Daily realized GoldGuard loss | 1.00% of min(balance, equity) |
| Weekly realized GoldGuard loss | 2.50% of min(balance, equity) |
| Runtime equity drawdown | 5.00% from runtime peak |
| Consecutive completed losses in server day | 2 |
| Unique GoldGuard position lifecycles opened in server day | 3 |
| Open GoldGuard positions across account | 1 |

Daily periods begin at broker/server midnight; weeks begin Monday 00:00 server time. Daily and weekly realized P/L includes profit, commission, swap, and fee for trading deals belonging to position IDs originally opened with GoldGuard's Magic Number. Manual exits of those positions remain associated with GoldGuard. Deposits, withdrawals, credit, tax, interest, manual positions, and other EAs are excluded. Mixed or incomplete ownership causes rejection.

The daily and weekly loss guards latch until the next server day/week. The runtime drawdown guard latches until the EA is removed. Its peak equity starts at max(balance, equity) and is **runtime-scoped**; it does not survive restart. Account history is refreshed periodically and before a hypothetical risk decision.

For a candidate, the broker's minimum volume is first priced to its stop with read-only `OrderCalcProfit`. If that minimum risks more than the allowed budget, the candidate is rejected. GoldGuard never increases risk to meet minimum volume. Otherwise raw volume is quantized **down** on the broker's min/max/step grid and rechecked with `OrderCalcProfit`. A broker aggregate volume limit also accounts for existing same-direction positions and pending orders. Unknown metadata or calculation failure rejects the candidate.

These are software defaults, not guarantees of profitability or absence of loss. Price gaps, slippage, and costs not present in the hypothetical estimate may increase realized loss. No Stop Loss order, Take Profit, or position management exists in Phase 3.
