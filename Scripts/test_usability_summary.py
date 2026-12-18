#!/usr/bin/env python3
"""Regression tests for Scripts/usability_summary.py using synthetic fixtures."""
import csv
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).with_name("usability_summary.py")
HEADER = [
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
CORE_TASKS = [
    "wallet_create",
    "cash_expense",
    "card_expense",
    "edit_transaction",
    "set_budget",
    "budget_insights",
    "find_transaction",
    "export_csv",
]
TIMES = [10, 12, 14, 16, 18]


def make_row(participant, task, **overrides):
    row = {
        "participant": participant,
        "task": task,
        "completed_unassisted": "yes",
        "time_seconds": "",
        "assistance_events": "0",
        "arithmetic_error": "no",
        "data_loss": "no",
        "eligible": "yes",
        "consent_recorded": "yes",
        "exclusion_reason": "",
        "notes": "",
    }
    row.update({key: str(value) for key, value in overrides.items()})
    return row


def baseline_rows(participants=("P01", "P02", "P03", "P04", "P05")):
    rows = []
    for index, participant in enumerate(participants):
        for task in CORE_TASKS:
            time_value = TIMES[index % len(TIMES)] if task == "cash_expense" else ""
            rows.append(make_row(participant, task, time_seconds=time_value))
    return rows


class UsabilitySummaryTests(unittest.TestCase):
    def run_summary(self, rows, header=HEADER):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "session-log.csv"
            with path.open("w", newline="", encoding="utf-8") as handle:
                writer = csv.DictWriter(handle, fieldnames=header)
                writer.writeheader()
                for row in rows:
                    writer.writerow({key: row.get(key, "") for key in header})
            result = subprocess.run(
                [sys.executable, str(SCRIPT), str(path)],
                capture_output=True,
                text=True,
                check=False,
            )
        return result.returncode, result.stdout, result.stderr

    def test_empty_log_is_not_collected(self):
        code, out, _ = self.run_summary([])
        self.assertEqual(code, 1)
        self.assertIn("NOT COLLECTED", out)

    def test_single_participant_is_not_verified_not_pass(self):
        code, out, _ = self.run_summary(baseline_rows(["P01"]))
        self.assertEqual(code, 3)
        self.assertIn("NOT VERIFIED", out)
        for line in out.splitlines():
            if "Unassisted " in line or "Median basic expense-entry" in line or "Arithmetic / data-loss" in line:
                self.assertNotIn("— PASS", line)

    def test_five_complete_participants_pass_with_denominators_and_median(self):
        code, out, _ = self.run_summary(baseline_rows())
        self.assertEqual(code, 0)
        self.assertIn("5 eligible (P01, P02, P03, P04, P05)", out)
        self.assertIn("Unassisted wallet_create: 5/5 (100.0%)", out)
        self.assertIn("Unassisted cash_expense: 5/5 (100.0%)", out)
        self.assertIn("Unassisted budget_insights: 5/5 (100.0%)", out)
        self.assertIn("median 14.00s from 5/5 eligible timings", out)
        self.assertIn("Overall: PASS", out)

    def test_duplicate_participant_task_rows_are_validation_error(self):
        rows = baseline_rows()
        rows.append(make_row("P03", "cash_expense", time_seconds="11"))
        code, _, err = self.run_summary(rows)
        self.assertEqual(code, 2)
        self.assertIn("duplicate participant/task rows: P03/cash_expense", err)

    def test_missing_core_task_is_not_verified(self):
        rows = [row for row in baseline_rows() if not (row["participant"] == "P05" and row["task"] == "budget_insights")]
        code, out, _ = self.run_summary(rows)
        self.assertEqual(code, 3)
        self.assertIn("missing valid results for P05", out)
        self.assertIn("Overall: NOT VERIFIED", out)

    def test_assisted_attempt_counts_as_failure_and_time_is_excluded_not_silently_dropped(self):
        rows = baseline_rows()
        for row in rows:
            if row["participant"] == "P05" and row["task"] == "cash_expense":
                row.update(
                    completed_unassisted="no",
                    assistance_events="2",
                    time_seconds="3",
                )
        code, out, _ = self.run_summary(rows)
        self.assertEqual(code, 3)
        self.assertIn("Unassisted cash_expense: 4/5 (80.0%)", out)
        self.assertIn("— FAIL", out)
        self.assertIn("P05: 3s — assisted/aborted attempt", out)
        self.assertIn("4/5 eligible timings used", out)
        self.assertIn("median 13.00s", out)
        self.assertIn("Overall: FAIL", out)

    def test_data_loss_flag_fails_criteria_and_is_listed(self):
        rows = baseline_rows()
        for row in rows:
            if row["participant"] == "P02" and row["task"] == "edit_transaction":
                row["data_loss"] = "yes"
        code, out, _ = self.run_summary(rows)
        self.assertEqual(code, 3)
        self.assertIn("data-loss events 1", out)
        self.assertIn("P02/edit_transaction: data_loss", out)
        self.assertIn("Overall: FAIL", out)

    def test_arithmetic_error_fails_criteria(self):
        rows = baseline_rows()
        for row in rows:
            if row["participant"] == "P01" and row["task"] == "set_budget":
                row["arithmetic_error"] = "yes"
        code, out, _ = self.run_summary(rows)
        self.assertEqual(code, 3)
        self.assertIn("arithmetic errors 1", out)
        self.assertIn("Overall: FAIL", out)

    def test_ineligible_or_unconsented_participant_is_excluded_and_cannot_reach_five(self):
        rows = baseline_rows(["P01", "P02", "P03", "P04", "P05"])
        for row in rows:
            if row["participant"] == "P05":
                row["consent_recorded"] = "no"
        code, out, _ = self.run_summary(rows)
        self.assertEqual(code, 3)
        self.assertIn("Participants: 4 eligible", out)
        self.assertIn("Excluded participants: P05 (consent not recorded)", out)
        self.assertIn("Overall: NOT VERIFIED", out)

    def test_explicit_exclusion_on_successful_attempt_marks_timing_not_verified(self):
        rows = baseline_rows()
        for row in rows:
            if row["participant"] == "P03" and row["task"] == "cash_expense":
                row["exclusion_reason"] = "moderator interruption"
        code, out, _ = self.run_summary(rows)
        self.assertEqual(code, 3)
        self.assertIn("P03:", out)
        self.assertIn("moderator interruption", out)
        self.assertIn("a completed unassisted cash_expense timing was missing or excluded — NOT VERIFIED", out)
        self.assertIn("Overall: NOT VERIFIED", out)

    def test_missing_time_on_successful_attempt_is_reported_not_silently_dropped(self):
        rows = baseline_rows()
        for row in rows:
            if row["participant"] == "P04" and row["task"] == "cash_expense":
                row["time_seconds"] = ""
        code, out, _ = self.run_summary(rows)
        self.assertEqual(code, 3)
        self.assertIn("P04: no time — missing time_seconds", out)
        self.assertIn("NOT VERIFIED", out)

    def test_completed_with_assistance_is_validation_error(self):
        rows = baseline_rows()
        for row in rows:
            if row["participant"] == "P01" and row["task"] == "wallet_create":
                row["assistance_events"] = "1"
        code, _, err = self.run_summary(rows)
        self.assertEqual(code, 2)
        self.assertIn("completed_unassisted=yes requires assistance_events=0", err)

    def test_unknown_task_and_malformed_bool_are_validation_errors(self):
        rows = baseline_rows()
        rows.append(make_row("P01", "create_wallet"))
        code, _, err = self.run_summary(rows)
        self.assertEqual(code, 2)
        self.assertIn("unknown task 'create_wallet'", err)

        rows = baseline_rows()
        rows[0]["eligible"] = "maybe"
        code, _, err = self.run_summary(rows)
        self.assertEqual(code, 2)
        self.assertIn("eligible must be yes/no", err)

    def test_inconsistent_eligibility_across_rows_is_validation_error(self):
        rows = baseline_rows()
        for row in rows:
            if row["participant"] == "P02" and row["task"] == "export_csv":
                row["eligible"] = "no"
        code, _, err = self.run_summary(rows)
        self.assertEqual(code, 2)
        self.assertIn("P02: eligible value is inconsistent", err)

    def test_ninety_percent_threshold_with_ten_participants_passes(self):
        participants = [f"P{index:02d}" for index in range(1, 11)]
        rows = baseline_rows(participants)
        for row in rows:
            if row["participant"] == "P10" and row["task"] == "cash_expense":
                row.update(completed_unassisted="no", assistance_events="1", time_seconds="8")
        code, out, _ = self.run_summary(rows)
        self.assertEqual(code, 0)
        self.assertIn("Unassisted cash_expense: 9/10 (90.0%)", out)
        self.assertIn("P10: 8s — assisted/aborted attempt", out)
        self.assertIn("Overall: PASS", out)

    def test_optional_offline_probe_does_not_block_pass(self):
        rows = baseline_rows()
        rows.append(make_row("P01", "offline_probe"))
        code, out, _ = self.run_summary(rows)
        self.assertEqual(code, 0)
        self.assertIn("Offline / denied-permission probe: 1/5 (20.0%)", out)
        self.assertIn("Overall: PASS", out)


if __name__ == "__main__":
    unittest.main()
