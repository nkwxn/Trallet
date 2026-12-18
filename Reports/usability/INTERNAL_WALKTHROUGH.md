# Internal Walkthrough — Engineering Self-Review

Date: 2026-12-17
Type: internal heuristic walkthrough using synthetic fixtures and automated
UI journeys. **This is not participant data and does not satisfy T5.5's
participant-based evaluation.**

## Scope

Walked through the eight study tasks on the iPhone 17 simulator (iOS 27.3)
using isolated synthetic stores via the DEBUG-only UI-test seed arguments.

## Observations by task

1. **Create a travel wallet** — Empty state, name/amount/currency fields,
   validation and wallet list creation work offline. Opening balance appears
   separately in wallet status. New Phase 5 duplicate-name test confirms two
   wallets with the same name stay independent and persist across relaunch.
2. **Cash expense** — Floating Add Transaction button opens the UIKit form;
   amount keypad validates with `Money.parse`; committed save updates the
   history and balance immediately. Invalid `0` amount keeps the draft and
   shows an actionable alert. Opening balance is view-only with no delete.
3. **Card expense** — Card selection, wallet totals and card spend update
   immediately. Editing card expense flows are covered by Phase 1/2 tests.
4. **Edit transaction** — Detail Edit is enabled for regular transactions;
   cancel confirmation protects drafts; commits reconcile totals and budgets.
5. **Set trip budget** — Budget editor is a single-save sheet with currency
   snapshot and over-budget state; remove confirmation is covered by
   Phase 3 journeys.
6. **Remaining budget and insights** — Budget progress card shows remaining
   amount and spending; Wallet options → Insights opens SwiftUI report with
   Swift Charts, category and payment breakdowns, unknown-date handling and
   stored-rate coverage. Report totals reconcile with `LedgerCalculator`.
7. **Find transaction and filters** — Search/filter works in-wallet; combined
   type/category/payment plus date range apply, cancel and reset correctly
   after fixing the date-range default defect (D5-1). The filter control hit
   area was raised to 44 pt after the accessibility audit flagged the system
   bookmark button (D5-2).
8. **Export CSV** — Wallet options → Export CSV explains scope, generates a
   protected staging file, presents native share sheet and cleans staging on
   cancel/reset while preserving previously shared files. CSV includes all
   kinds, exact amounts, rate snapshots and formula neutralization; export is
   independent of active filters.

## Observations / friction

- Transaction history footer sizing was inconsistent between the controller,
  DESIGN.md and the section-height regression test; reconciled to the intended
  18 pt standard / 56 pt final footer and hidden archived/empty footers (D5-3).
- The filter date-range UI displayed default dates but Apply did not persist
  them unless a picker was touched (D5-1 — fixed).
- System search-bar bookmark button was smaller than the 44 pt minimum touch
  target (D5-2 — fixed with a custom 44 pt trailing button).
- Privacy manifest lacked the FileTimestamp required-reason declaration despite
  reading export staging file modification dates (D5-4 — fixed).
- The Analysis tab is commented out in the pre-existing `TabContainerView`
  working tree (PRD/DESIGN mention a placeholder tab). This predates Phase 5
  and was preserved; flagged for maintainer decision, not changed in scope.
- UIKit/Storyboard strings are not yet wrapped with `NSLocalizedString`; the
  String Catalog covers SwiftUI feature strings and key legacy strings.
  Future Indonesian localization still needs UIKit extraction.
- VoiceOver on device, Increase Contrast, iPad/landscape and full AX-size
  traversal require human/manual checks and remain pending.

## Conclusion

No critical or high-severity defects remain in automated/local checks after
the fixes above. Participant usability metrics and physical-device performance
acceptance remain pending maintainer/study execution.


## S020 addendum (2026-12-17)

- Re-walked core flows through automated UI tests: combined filters apply/cancel/reset/empty state, manual location after denied location permission, offline budget edit, accessibility audits across all primary screens, iPad portrait/landscape captures, and 1,000-transaction launch/save/scroll stress tests.
- Observed and logged M5-7: at the largest accessibility text size the wallet status summary card truncates income/expense labels. At AX XXXL the budget card requires scrolling above the floating tab bar before tapping.
- No participant results were collected; `Scripts/usability_summary.py` prints `NOT COLLECTED` for the empty `SESSION_LOG.csv`.
