# Formative Usability Study — Anonymized Results Template

Status: **NOT COLLECTED** — no participant sessions have been conducted yet.
Record raw anonymized rows in `SESSION_LOG.csv` (columns defined in
`MODERATOR_HANDOFF.md`) and run
`python3 Scripts/usability_summary.py Reports/usability/SESSION_LOG.csv` to
produce the completion rates (with denominators), exclusions and medians below.
The script returns non-zero until all PRD criteria PASS with at least five
distinct eligible consenting participants and valid results for every core task;
a 1/1 result is NOT VERIFIED and is not a pass.
Do not fill in numbers or quotes without real sessions and consent. Delete
placeholders only as actual anonymized data is entered.

## Participants

| Code | iOS experience (self-rated) | Accessibility settings used | Consent recording? | Notes |
|---|---|---|---|---|
| P01 | | | | |
| P02 | | | | |
| P03 | | | | |
| P04 | | | | |
| P05 | | | | |

Target: at least five consenting participants using synthetic data only.

## Task results

Completion = completed without moderator assistance. Time = active task time
in seconds (basic expense-entry time measured from wallet selection to commit).

| Task | Completed / attempted | Unassisted completion % | Times (s) | Median time (s) | Assistance events | Errors resolved |
|---|---|---|---|---|---|---|
| 1 Wallet creation | | | | | | |
| 2 Cash expense entry | | | | | | |
| 3 Card expense entry | | | | | | |
| 4 Edit transaction | | | | | | |
| 5 Set trip budget | | | | | | |
| 6 Remaining budget + insights | | | | | | |
| 7 Find transaction + filters | | | | | | |
| 8 Export CSV / share cancel | | | | | | |

## PRD success criteria check

| Criterion | Target | Actual | Pass? |
|---|---|---|---|
| Unassisted wallet creation | >= 90% | | |
| Unassisted expense entry | >= 90% | | |
| Unassisted viewing remaining budget | >= 90% | | |
| Median basic expense-entry time after wallet selection | <= 15 s | | |
| Arithmetic / data-loss errors | 0 | | |

## Qualitative themes

- Confusions / missing cues (with task, participant code and verbatim quote):
- Accessibility friction (text size, VoiceOver, contrast, touch targets):
- Offline / permission-denied observations:
- Positive feedback:
- Feature requests / expectations (out of scope vs candidate):

## Defects raised from study

| ID | Task | Participant(s) | Severity (Critical/High/Medium/Low) | Reproduction | Root cause | Fix / status | Retest |
|---|---|---|---|---|---|---|---|
| | | | | | | | |

## Moderator notes and limitations

Record sample size, recruitment bias, device/runtime, whether sessions were
remote/in person, and any tasks skipped. Do not generalize small-sample results.
