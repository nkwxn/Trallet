# Phase 5 Formative Usability Study — Materials

Status: prepared; participant sessions not conducted in this engineering pass.
No participant data, completion rates, timings or quotes are fabricated here.
Record actual sessions in `RESULTS_TEMPLATE.md` only after consent is obtained.

## Study objective

Evaluate whether a first-time traveler can complete Trallet's core offline
journeys without assistance and within the PRD success criteria:

- At least 90% unassisted completion for wallet creation, expense entry, and
  viewing remaining budget.
- Median basic expense-entry time of 15 seconds or less after wallet selection.
- No arithmetic or data-loss errors.

## Participants

Recruit at least five consenting adults who have tracked travel spending or
plan to travel. Include a mix of iOS experience levels and at least one person
who uses larger text or accessibility features if available. Do not include
project maintainers or engineers who built the app. Sessions use synthetic
travel data only; never ask a participant to enter real financial records,
receipts, locations or credentials.

## Session setup

- Duration: 30–40 minutes per participant, in person or over screen share.
- Device: iPhone running the current Debug/TestFlight-equivalent build; if
  using the participant's phone, use a fresh synthetic store or Reset All Data
  only after confirming no real data is present.
- Settings recorded before each session: appearance (light/dark/system), text
  size, Reduce Motion, network state (offline airplane mode for at least one
  task), and whether permission prompts are denied.
- Quiet room, no leading hints from the moderator. Moderator may only answer
  questions with "What would you do next?" until a task is declared blocked.
- Capture completion, time, assistance count, errors and verbatim observations
  on `OBSERVATION_CHECKLIST.md`. Recordings require separate explicit consent;
  otherwise take timestamped notes only.

## Data handling and anonymization

Assign participant codes P01–P05+ in session order; never store names, phone
numbers or real transaction details. Aggregate and pseudonymized notes are
kept in `Reports/` only. Delete recordings and raw device stores after the
study unless the participant consents to retention. Withdrawal is possible at
any time with no penalty.

## Artifacts

- `CONSENT_GUIDANCE.md` — consent script and data-handling guidance.
- `TASK_SCRIPT.md` — synthetic travel scenario and eight task prompts.
- `OBSERVATION_CHECKLIST.md` — per-task timing, completion and error log.
- `RESULTS_TEMPLATE.md` — anonymized results table and summary template.
- `SESSION_LOG.csv` — one row per participant/task for direct import into the summary script.
- `../../Scripts/usability_summary.py` — computes completion rates with denominators, median timings and PRD pass/fail; prints NOT COLLECTED when empty.
- `INTERNAL_WALKTHROUGH.md` — engineering self-walkthrough (not participant data).
