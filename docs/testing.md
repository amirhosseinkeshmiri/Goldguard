# Testing

The test plan will be developed in later phases. No backtest results exist for Phase 1.

For a manual Phase 1 smoke check:

1. Open `GoldGuard.mq5` in MetaEditor, press **F7**, and confirm **0 errors, 0 warnings**.
2. Open the broker's gold symbol on an **M15** chart and attach GoldGuard with `InpRequireDemoAccount = true`.
3. Read the grouped startup diagnostics. On a demo account, confirm **Account Type: DEMO** and inspect the readiness result.
4. In **Market Watch → right-click symbol → Specification**, compare Volume Min, Volume Max, Volume Step, Contract Size, Tick Size, and Stops Level with GoldGuard's log.
5. Confirm that GoldGuard opened no trades. Remove the EA and check the deinitialization reason and tick count in the log.

For the safety gate, attaching it to a real account with the default input must leave the EA attached and report **NOT READY FOR FUTURE TRADING**. No runtime test result is claimed here.
