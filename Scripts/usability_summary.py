#!/usr/bin/env python3
"""Summarize anonymized usability session logs against the PRD criteria.

Usage:
    python3 Scripts/usability_summary.py Reports/usability/SESSION_LOG.csv

CSV columns (header required):
    participant,task,completed_unassisted,time_seconds,assistance_events,arithmetic_error,notes

`task` is one of: wallet_create, cash_expense, card_expense, edit_transaction,
set_budget, budget_insights, find_transaction, export_csv, offline_probe.

The script only reports data present in the file. With no data rows it prints
that results are not collected and exits non-zero so it cannot be mistaken for
completed participant evidence.
"""
import csv
import statistics
import sys
from collections import defaultdict

TASKS = [
    ("wallet_create", "Create a travel wallet"),
    ("cash_expense", "Record a cash expense"),
    ("card_expense", "Record a card expense"),
    ("edit_transaction", "Edit a transaction"),
    ("set_budget", "Set a trip budget"),
    ("budget_insights", "View remaining budget and insights"),
    ("find_transaction", "Find a previous transaction"),
    ("export_csv", "Export a CSV report"),
]
PRD_UNASSISTED_TASKS = ["wallet_create", "cash_expense", "budget_insights"]
MIN_PARTICIPANTS = 5


def parse_bool(value: str) -> bool:
    return value.strip().lower() in {"1", "true", "yes", "y"}


def main() -> int:
    if len(sys.argv) != 2:
        print("usage: usability_summary.py <session-log.csv>", file=sys.stderr)
        return 2
    path = sys.argv[1]
    with open(path, newline="", encoding="utf-8") as handle:
        rows = [row for row in csv.DictReader(handle) if (row.get("participant") or "").strip()]
    if not rows:
        print("Status: NOT COLLECTED — the session log has no participant rows.")
        print(f"Required: at least {MIN_PARTICIPANTS} consenting participants with anonymized rows.")
        return 1

    participants = sorted({row["participant"].strip() for row in rows})
    by_task = defaultdict(list)
    for row in rows:
        by_task[row["task"].strip()].append(row)

    print(f"Participants: {len(participants)} ({', '.join(participants)})")
    if len(participants) < MIN_PARTICIPANTS:
        print(f"WARNING: fewer than {MIN_PARTICIPANTS} participants; formative only.")

    print("\nTask completion (unassisted)")
    for task_id, label in TASKS:
        task_rows = by_task.get(task_id, [])
        if not task_rows:
            print(f"  {label}: no attempts recorded")
            continue
        done = sum(1 for row in task_rows if parse_bool(row.get("completed_unassisted", "")))
        total = len(task_rows)
        rate = 100.0 * done / total
        times = [float(row["time_seconds"]) for row in task_rows if (row.get("time_seconds") or "").strip()]
        median = f"{statistics.median(times):.1f}s" if times else "n/a"
        print(f"  {label}: {done}/{total} ({rate:.1f}%), median time {median}")

    cash_times = [
        float(row["time_seconds"])
        for row in by_task.get("cash_expense", [])
        if (row.get("time_seconds") or "").strip()
    ]
    arithmetic_errors = sum(
        1 for row in rows if parse_bool(row.get("arithmetic_error", ""))
    )

    print("\nPRD criteria")
    for task_id in PRD_UNASSISTED_TASKS:
        task_rows = by_task.get(task_id, [])
        done = sum(1 for row in task_rows if parse_bool(row.get("completed_unassisted", "")))
        total = len(task_rows)
        if total:
            rate = 100.0 * done / total
            print(f"  Unassisted {task_id}: {done}/{total} ({rate:.1f}%) — target >= 90%: {'PASS' if rate >= 90.0 else 'FAIL'}")
        else:
            print(f"  Unassisted {task_id}: no attempts — NOT VERIFIED")
    if cash_times:
        median_cash = statistics.median(cash_times)
        print(
            f"  Median basic expense-entry time: {median_cash:.2f}s — target <= 15s: "
            f"{'PASS' if median_cash <= 15.0 else 'FAIL'}"
        )
    else:
        print("  Median basic expense-entry time: no timings — NOT VERIFIED")
    print(f"  Arithmetic/data errors recorded: {arithmetic_errors} — target 0: {'PASS' if arithmetic_errors == 0 else 'FAIL'}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
