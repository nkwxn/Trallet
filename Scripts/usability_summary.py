#!/usr/bin/env python3
"""Summarize anonymized usability session logs against the PRD criteria.

Usage:
    python3 Scripts/usability_summary.py Reports/usability/SESSION_LOG.csv

CSV columns (header required; one row per participant and task):
    participant,task,completed_unassisted,time_seconds,assistance_events,
    arithmetic_error,data_loss,eligible,consent_recorded,exclusion_reason,notes

Rules enforced:
- Participants must be explicitly `eligible=yes` (consenting adult who did not
  build the app) and `consent_recorded=yes` on every one of their rows.
- `completed_unassisted=yes` requires `assistance_events=0`; assisted or
  aborted attempts are recorded as `completed_unassisted=no` and count as
  failures in the denominator (never silently dropped).
- Duplicate participant/task rows, unknown tasks and malformed booleans or
  numbers are validation errors (exit 2).
- Success criteria are only reported as PASS with at least five distinct
  eligible participants and a valid result for every core task for each of
  them. A 1/1 result is NOT VERIFIED.
- Basic expense-entry time is the `cash_expense` time measured from wallet
  selection to committed save. Only completed-unassisted attempts with a
  positive numeric time and no `exclusion_reason` count toward the median.
  Excluded, assisted/aborted or failed timings are always listed explicitly.

Exit codes: 0 = all PRD criteria PASS; 1 = NOT COLLECTED (no rows);
2 = usage/input/validation error; 3 = FAIL or NOT VERIFIED.
"""
import csv
import statistics
import sys
from collections import defaultdict
from dataclasses import dataclass

CORE_TASKS = [
    ("wallet_create", "Create a travel wallet"),
    ("cash_expense", "Record a cash expense"),
    ("card_expense", "Record a card expense"),
    ("edit_transaction", "Edit a transaction"),
    ("set_budget", "Set a trip budget"),
    ("budget_insights", "View remaining budget and insights"),
    ("find_transaction", "Find a previous transaction"),
    ("export_csv", "Export a CSV report"),
]
OPTIONAL_TASKS = [("offline_probe", "Offline / denied-permission probe")]
ALL_TASKS = CORE_TASKS + OPTIONAL_TASKS
CORE_TASK_IDS = [task_id for task_id, _ in CORE_TASKS]
TASK_LABELS = dict(ALL_TASKS)
PRD_UNASSISTED_TASKS = ["wallet_create", "cash_expense", "budget_insights"]
MIN_PARTICIPANTS = 5
MEDIAN_TARGET_SECONDS = 15.0
UNASSISTED_TARGET_PERCENT = 90.0
REQUIRED_COLUMNS = [
    "participant",
    "task",
    "completed_unassisted",
    "time_seconds",
    "assistance_events",
    "arithmetic_error",
    "data_loss",
    "eligible",
    "consent_recorded",
    "exclusion_reason",
    "notes",
]


class ValidationError(Exception):
    pass


@dataclass
class Row:
    participant: str
    task: str
    completed_unassisted: bool
    time_seconds: float | None
    assistance_events: int
    arithmetic_error: bool
    data_loss: bool
    eligible: bool
    consent_recorded: bool
    exclusion_reason: str
    notes: str


def parse_bool(value, field, where):
    text = (value or "").strip().lower()
    if text in {"yes", "true", "1", "y"}:
        return True
    if text in {"no", "false", "0", "n"}:
        return False
    raise ValidationError(f"{where}: {field} must be yes/no (got {value!r})")


def parse_time(value, where):
    text = (value or "").strip()
    if not text:
        return None
    try:
        seconds = float(text)
    except ValueError as error:
        raise ValidationError(f"{where}: time_seconds must be a number (got {value!r})") from error
    if seconds <= 0:
        raise ValidationError(f"{where}: time_seconds must be greater than zero (got {value!r})")
    return seconds


def parse_int(value, field, where):
    text = (value or "").strip()
    try:
        number = int(text)
    except ValueError as error:
        raise ValidationError(f"{where}: {field} must be an integer (got {value!r})") from error
    if number < 0:
        raise ValidationError(f"{where}: {field} must be zero or greater (got {value!r})")
    return number


def load_rows(path):
    with open(path, newline="", encoding="utf-8") as handle:
        reader = csv.DictReader(handle)
        if reader.fieldnames is None:
            raise ValidationError("CSV has no header row")
        missing_columns = [c for c in REQUIRED_COLUMNS if c not in reader.fieldnames]
        if missing_columns:
            raise ValidationError("CSV is missing required columns: " + ", ".join(missing_columns))
        raw_rows = [row for row in reader if any((row.get(col) or "").strip() for col in reader.fieldnames)]
    rows = []
    seen = {}
    for index, raw in enumerate(raw_rows, start=2):
        where = f"line {index}"
        participant = (raw.get("participant") or "").strip()
        task = (raw.get("task") or "").strip()
        if not participant:
            raise ValidationError(f"{where}: participant is required")
        if task not in TASK_LABELS:
            raise ValidationError(
                f"{where}: unknown task {task!r}; expected one of {', '.join(TASK_LABELS)}"
            )
        key = (participant, task)
        if key in seen:
            raise ValidationError(
                f"duplicate participant/task rows: {participant}/{task} on lines {seen[key]} and {index}"
            )
        seen[key] = index
        completed = parse_bool(raw.get("completed_unassisted"), "completed_unassisted", where)
        assistance = parse_int(raw.get("assistance_events"), "assistance_events", where)
        if completed and assistance > 0:
            raise ValidationError(
                f"{where}: completed_unassisted=yes requires assistance_events=0 (got {assistance})"
            )
        rows.append(
            Row(
                participant=participant,
                task=task,
                completed_unassisted=completed,
                time_seconds=parse_time(raw.get("time_seconds"), where),
                assistance_events=assistance,
                arithmetic_error=parse_bool(raw.get("arithmetic_error"), "arithmetic_error", where),
                data_loss=parse_bool(raw.get("data_loss"), "data_loss", where),
                eligible=parse_bool(raw.get("eligible"), "eligible", where),
                consent_recorded=parse_bool(raw.get("consent_recorded"), "consent_recorded", where),
                exclusion_reason=(raw.get("exclusion_reason") or "").strip(),
                notes=(raw.get("notes") or "").strip(),
            )
        )
    return rows


def validate_participant_consistency(rows):
    by_participant = defaultdict(list)
    for row in rows:
        by_participant[row.participant].append(row)
    for participant, participant_rows in sorted(by_participant.items()):
        eligible_values = {row.eligible for row in participant_rows}
        consent_values = {row.consent_recorded for row in participant_rows}
        if len(eligible_values) > 1:
            raise ValidationError(f"{participant}: eligible value is inconsistent across rows")
        if len(consent_values) > 1:
            raise ValidationError(f"{participant}: consent_recorded value is inconsistent across rows")
    return by_participant


def criterion(ok, label, detail):
    status = "PASS" if ok else "FAIL"
    return status, f"  {label}: {detail} — {status}"


def main(argv=None):
    argv = sys.argv if argv is None else argv
    if len(argv) != 2:
        print("usage: usability_summary.py <session-log.csv>", file=sys.stderr)
        return 2
    path = argv[1]
    try:
        rows = load_rows(path)
    except ValidationError as error:
        print(f"ERROR: {error}", file=sys.stderr)
        return 2
    except OSError as error:
        print(f"ERROR: cannot read {path}: {error}", file=sys.stderr)
        return 2

    if not rows:
        print("Status: NOT COLLECTED — the session log has no participant rows.")
        print(f"Required: at least {MIN_PARTICIPANTS} consenting eligible participants with anonymized rows.")
        return 1

    try:
        by_participant = validate_participant_consistency(rows)
    except ValidationError as error:
        print(f"ERROR: {error}", file=sys.stderr)
        return 2

    eligible_participants = []
    excluded_participants = []
    for participant, participant_rows in sorted(by_participant.items()):
        first = participant_rows[0]
        if first.eligible and first.consent_recorded:
            eligible_participants.append(participant)
        else:
            reasons = []
            if not first.eligible:
                reasons.append("not eligible")
            if not first.consent_recorded:
                reasons.append("consent not recorded")
            excluded_participants.append((participant, ", ".join(reasons)))

    print(f"Participants: {len(eligible_participants)} eligible ({', '.join(eligible_participants) or 'none'})")
    if excluded_participants:
        print("Excluded participants: " + "; ".join(f"{p} ({r})" for p, r in excluded_participants))
    if len(eligible_participants) < MIN_PARTICIPANTS:
        print(
            f"NOTE: fewer than {MIN_PARTICIPANTS} eligible consenting participants; "
            "PRD criteria are NOT VERIFIED."
        )

    rows_by_key = {(row.participant, row.task): row for row in rows}
    tasks_complete = len(eligible_participants) >= MIN_PARTICIPANTS

    print("\nTask completion (unassisted, eligible participants)")
    completion_results = {}
    for task_id, label in ALL_TASKS:
        present = [rows_by_key[(p, task_id)] for p in eligible_participants if (p, task_id) in rows_by_key]
        missing = [p for p in eligible_participants if (p, task_id) not in rows_by_key]
        if task_id in CORE_TASK_IDS and missing:
            tasks_complete = False
        if not eligible_participants:
            print(f"  {label}: no eligible participants — NOT VERIFIED")
            completion_results[task_id] = "NOT VERIFIED"
            continue
        if task_id not in CORE_TASK_IDS and not present:
            print(f"  {label}: no attempts recorded — NOT RUN")
            completion_results[task_id] = "NOT RUN"
            continue
        done = sum(1 for row in present if row.completed_unassisted)
        denominator = len(eligible_participants)
        rate = 100.0 * done / denominator
        missing_note = f", {len(missing)} missing result(s)" if missing else ""
        if len(eligible_participants) < MIN_PARTICIPANTS or (task_id in CORE_TASK_IDS and missing):
            status = "NOT VERIFIED"
        elif task_id in PRD_UNASSISTED_TASKS:
            status = "PASS" if rate >= UNASSISTED_TARGET_PERCENT else "FAIL"
        else:
            status = "REPORTED"
        completion_results[task_id] = status
        print(
            f"  {label}: {done}/{denominator} ({rate:.1f}%), "
            f"assisted/aborted {denominator - done}{missing_note} — {status}"
        )

    # Expense-entry timing: only completed-unassisted cash_expense attempts with
    # a positive time and no exclusion_reason are used in the median.
    used_timings = []
    excluded_timings = []
    successful_missing_timing = False
    for participant in eligible_participants:
        row = rows_by_key.get((participant, "cash_expense"))
        if row is None:
            continue
        if not row.completed_unassisted:
            excluded_timings.append(
                (participant, row.time_seconds, "assisted/aborted attempt (not an unassisted completion)")
            )
            continue
        if row.exclusion_reason:
            excluded_timings.append((participant, row.time_seconds, row.exclusion_reason))
            successful_missing_timing = True
            continue
        if row.time_seconds is None:
            excluded_timings.append((participant, None, "missing time_seconds"))
            successful_missing_timing = True
            continue
        used_timings.append(row.time_seconds)

    print("\nTiming")
    print(
        f"  Basic expense-entry time (cash_expense, wallet selection to committed save): "
        f"{len(used_timings)}/{len(eligible_participants)} eligible timings used"
    )
    if excluded_timings:
        print("  Excluded timings (never used in the median):")
        for participant, seconds, reason in excluded_timings:
            value = f"{seconds:g}s" if seconds is not None else "no time"
            print(f"    {participant}: {value} — {reason}")
    else:
        print("  Excluded timings: none")

    print("\nPRD criteria")
    criteria = []
    for task_id in PRD_UNASSISTED_TASKS:
        rows_for_task = [
            rows_by_key[(p, task_id)] for p in eligible_participants if (p, task_id) in rows_by_key
        ]
        missing = [p for p in eligible_participants if (p, task_id) not in rows_by_key]
        done = sum(1 for row in rows_for_task if row.completed_unassisted)
        denominator = len(eligible_participants)
        if denominator < MIN_PARTICIPANTS:
            status = "NOT VERIFIED"
            detail = (
                f"{done}/{denominator} eligible participants "
                f"(requires >= {MIN_PARTICIPANTS} eligible participants; target >= 90%)"
            )
            criteria.append(status)
        elif missing:
            status = "NOT VERIFIED"
            detail = (
                f"{done}/{denominator} ({100.0 * done / denominator:.1f}%); "
                f"missing valid results for {', '.join(missing)}"
            )
            criteria.append(status)
        else:
            rate = 100.0 * done / denominator
            status = "PASS" if rate >= UNASSISTED_TARGET_PERCENT else "FAIL"
            detail = f"{done}/{denominator} ({rate:.1f}%) — target >= 90%"
            criteria.append(status)
        print(f"  Unassisted {task_id}: {detail} — {status}")

    if len(eligible_participants) < MIN_PARTICIPANTS:
        status = "NOT VERIFIED"
        detail = (
            f"{len(used_timings)}/{len(eligible_participants)} timings used; "
            f"requires >= {MIN_PARTICIPANTS} eligible participants"
        )
    elif successful_missing_timing:
        status = "NOT VERIFIED"
        detail = "a completed unassisted cash_expense timing was missing or excluded"
    elif not used_timings:
        status = "NOT VERIFIED"
        detail = "no valid basic expense-entry timings"
    else:
        median = statistics.median(used_timings)
        status = "PASS" if median <= MEDIAN_TARGET_SECONDS else "FAIL"
        detail = (
            f"median {median:.2f}s from {len(used_timings)}/{len(eligible_participants)} eligible timings "
            f"(excluded {len(excluded_timings)}) — target <= {MEDIAN_TARGET_SECONDS:g}s"
        )
    criteria.append(status)
    print(f"  Median basic expense-entry time: {detail} — {status}")

    eligible_rows = [row for row in rows if row.participant in set(eligible_participants)]
    arithmetic_rows = [row for row in eligible_rows if row.arithmetic_error]
    data_loss_rows = [row for row in eligible_rows if row.data_loss]
    error_count = len(arithmetic_rows) + len(data_loss_rows)
    if len(eligible_participants) < MIN_PARTICIPANTS or not tasks_complete:
        status = "NOT VERIFIED"
        detail = (
            f"arithmetic errors {len(arithmetic_rows)}, data-loss events {len(data_loss_rows)}; "
            "requires >= 5 eligible participants with complete core results"
        )
    else:
        status = "PASS" if error_count == 0 else "FAIL"
        detail = (
            f"arithmetic errors {len(arithmetic_rows)}, data-loss events {len(data_loss_rows)} — target 0"
        )
    criteria.append(status)
    print(f"  Arithmetic / data-loss errors: {detail} — {status}")
    if arithmetic_rows or data_loss_rows:
        print("  Error rows:")
        for row in arithmetic_rows + data_loss_rows:
            flags = []
            if row.arithmetic_error:
                flags.append("arithmetic_error")
            if row.data_loss:
                flags.append("data_loss")
            print(f"    {row.participant}/{row.task}: {', '.join(flags)}")

    if all(state == "PASS" for state in criteria):
        print("\nOverall: PASS")
        return 0
    if any(state == "FAIL" for state in criteria):
        print("\nOverall: FAIL")
        return 3
    print("\nOverall: NOT VERIFIED")
    return 3


if __name__ == "__main__":
    raise SystemExit(main())
