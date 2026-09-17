# Testing

The test plan will be developed in later phases. No backtest results exist for Phase 0.

For a manual Phase 0 smoke check, compile `GoldGuard.mq5` in MetaEditor, attach it to a chart, verify the initialization log and continued attachment, allow ticks to arrive, and remove it. Check the deinitialization reason and tick count in the log. Verify that no orders or positions were created.
