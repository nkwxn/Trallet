# Observation Checklist

Participant code: `P__` (never record names or real data)
Date: `____-__-__`  Moderator: `____`
Device/iOS: `______________`  Build/commit: `______________`
Appearance: system / light / dark  |  Text size: default / larger / AX size
Reduce Motion: on / off  |  Network: offline (airplane mode) / online
Permission state: camera denied/granted, photos denied/granted, location denied/granted

## Per-task log

For each task record: start/end timestamps (or stopwatch), unassisted completion
yes/no, assistance prompts (count and brief quote), errors/mis-taps, data or
arithmetic anomalies, accessibility friction, verbatim quote.

Expense-entry timing (Task 2 only): start the stopwatch when the participant
selects/opens the Harbor Trip wallet; stop when the committed transaction row
is visible after tapping Save. Do not include reading the prompt or Task 1.
Record any interruption/exclusion reason in `exclusion_reason`; never silently
drop a failed, assisted, missing or excluded timing. Record data-loss and
arithmetic anomalies separately (`data_loss`, `arithmetic_error`).

| Task | Completed unassisted? (Y/N) | Time (s) | Assistance (count / note) | Errors / recoveries | Quote / observation |
|---|---|---|---|---|---|
| 1 Wallet creation | | | | | |
| 2 Cash expense | | | | | |
| 3 Card expense | | | | | |
| 4 Edit transaction | | | | | |
| 5 Set trip budget | | | | | |
| 6 Remaining + insights | | | | | |
| 7 Find transaction/filter | | | | | |
| 8 Export CSV/share cancel | | | | | |
| Optional offline/denied | | | | | |

## Arithmetic / data-loss checks (moderator verifies after each task)

- Opening balance USD 500 is shown separately and never counted as expense.
- After task 2: balance USD 475, expense total USD 25.
- After task 3/4: expense total USD 70 (25 + 45), card spend USD 45.
- After top-up probe (if done): balance and top-up funding separate from spend.
- Budget remaining = USD 300 − expenses (USD 230 after tasks 2–4), never mixes
  currencies or includes top-ups/opening balance.
- Insights total equals history expense total; filter/search never changes
  Insights or exported CSV contents.
- No duplicated transactions/wallets after Save/Export/Archive/Delete; relaunch
  (if performed) preserves exactly the same ledger.

## Severity classification quick reference

- **Critical**: data loss, incorrect financial record, security exposure, unusable app.
- **High**: broken core workflow, persistent crash, major accessibility barrier.
- **Medium**: degraded experience with a workaround.
- **Low**: minor visual inconsistency or non-blocking issue.

## Session close

- Restore simulator/device appearance, text size and network after session.
- Remove synthetic store and any temporary exports.
- File consent record separately under the participant code.
- Transfer findings to `RESULTS_TEMPLATE.md` only after anonymization.
