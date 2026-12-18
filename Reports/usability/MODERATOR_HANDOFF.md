# Moderator Handoff — Formative Usability Study

Status: **T5.5 OPEN — participant results not collected.** No participant
sessions have been run; nothing here is participant evidence. Do not recruit,
contact or record anyone on the maintainer's behalf; the maintainer runs the
sessions and records anonymized rows.

## Before a session

1. Read `STUDY_PLAN.md`, `CONSENT_GUIDANCE.md`, `TASK_SCRIPT.md` and
   `OBSERVATION_CHECKLIST.md`.
2. Confirm the participant is an adult who has **not** built the app, read the
   consent information and signed/recorded consent separately under the
   participant code (e.g. `P01`). Never store names or the consent record in
   this folder.
3. Use a device with a **synthetic isolated store** (the DEBUG UI-test store or
   a confirmed empty app store) and synthetic Harbor Trip data only. Never ask
   the participant to enter real receipts, transactions, locations or
   credentials.
4. Record pre-session settings: device/iOS/build SHA, language/region,
   appearance, text size, Reduce Motion, network state, permission state.

## Timing definition (used by `usability_summary.py`)

- **Basic expense-entry time** is Task 2 (`cash_expense`) only, measured with a
  stopwatch from the moment the participant selects/opens the Harbor Trip
  wallet to the moment the committed transaction appears in the refreshed
  history (Save tapped and row visible). Do not include reading the prompt,
  setting up the wallet (Task 1), or moderator debrief.
- Only `completed_unassisted=yes` attempts with a positive `time_seconds` and
  an empty `exclusion_reason` are used in the median.
- Assisted/aborted attempts are recorded with `completed_unassisted=no` and
  still count as failures in the denominator. If a time was recorded, it is
  listed as an excluded timing, never silently dropped.
- If a successful attempt has an interruption (e.g. moderator/device
  interruption, notification, media/network action outside the task), record
  the reason in `exclusion_reason`; the script reports it as an exclusion and
  marks the timing criterion NOT VERIFIED instead of silently dropping it.
- Missing or non-positive timings are validation/reporting issues; do not
  invent a time.

## Recording rows (`SESSION_LOG.csv`)

One row per participant and task. Header:

```
participant,task,completed_unassisted,time_seconds,assistance_events,arithmetic_error,data_loss,eligible,consent_recorded,exclusion_reason,notes
```

- `task`: `wallet_create`, `cash_expense`, `card_expense`, `edit_transaction`,
  `set_budget`, `budget_insights`, `find_transaction`, `export_csv` (all eight
  required per eligible participant) or optional `offline_probe`.
- `completed_unassisted`: `yes` only when the participant completed the task
  with zero moderator help. `completed_unassisted=yes` requires
  `assistance_events=0`.
- `assistance_events`: integer count of moderator hints/actions.
- `arithmetic_error` / `data_loss`: `yes`/`no`; either `yes` fails the
  zero-error criterion. Record exact detail in `notes` (synthetic values only).
- `eligible` / `consent_recorded`: `yes`/`no`, consistent across all rows for a
  participant. Only eligible consenting adults count toward the five-participant
  requirement.
- Do not duplicate participant/task rows. Blank rows are ignored; missing
  optional tasks do not block; missing core tasks make that criterion NOT
  VERIFIED.

## After each session

- Verify the arithmetic checks in `OBSERVATION_CHECKLIST.md` on the synthetic
  store; restore temporary device settings and remove the synthetic store.
- Enter the rows into `SESSION_LOG.csv` and complete the qualitative sections
  of `RESULTS_TEMPLATE.md` (anonymized quotes only).

## Summary command

```sh
python3 Scripts/usability_summary.py Reports/usability/SESSION_LOG.csv
python3 -m unittest discover -s Scripts -p "test_*.py"
```

The script exits `0` only when all PRD criteria PASS with at least five
distinct eligible consenting participants and complete core-task results;
`1` = NOT COLLECTED (empty); `2` = validation/usage error; `3` = FAIL or NOT
VERIFIED. A 1/1 result prints NOT VERIFIED, never PASS.

## Scoring dry-run (synthetic fixtures, 2026-12-18)

`Scripts/test_usability_summary.py` runs 16 fixture tests against the script
(no real participant data): empty log NOT COLLECTED; 1/1 NOT VERIFIED; 5/5
complete participants PASS with denominators and median 14.00 s; 10 participants
with 9/10 (90.0%) PASS; duplicate participant/task rows rejected (exit 2);
missing core task NOT VERIFIED; assisted attempt counts as 4/5 FAIL with its
time listed as excluded and median computed from the remaining valid timings;
data-loss and arithmetic-error flags FAIL and list the rows; ineligible or
unconsented participants excluded and cannot reach five; explicit exclusion or
missing time on a successful attempt marks timing NOT VERIFIED; assisted flags
on a "yes" row, unknown task, malformed boolean and inconsistent eligibility
are validation errors; optional offline probe does not block PASS.

## Remaining gates (T5.5)

- At least five consenting eligible adult participants who did not build the
  app, using the existing eight-task script and isolated synthetic data.
- 5/5 unassisted (≥90%) for wallet creation, expense entry and remaining
  budget; median cash-expense time ≤ 15 s from wallet selection to committed
  save; zero arithmetic or data-loss errors.
- Triage findings in `PHASE5_DEFECT_LOG.md`, fix and retest release blockers,
  and obtain owner sign-off for any unresolved lower-severity issue.
