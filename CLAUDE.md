# Trallet | Claude Code Instructions

@AGENTS.md

## Claude-specific workflow

`AGENTS.md` is the canonical shared behavior and engineering contract. Follow it in full; if the import is unavailable, open the file directly. These instructions supplement it and must not diverge from it. Codex and other agents use AGENTS.md directly.

### At session start

1. Read `MEMORY.md` and `TASKS.md`. Inspect `git status --short` and active branch. Read the relevant PRD, architecture, design and phase sections.
2. Select the next unblocked task or the maintainer's requested task. Restate the acceptance criteria and propose a small implementation plan for multi-file work.
3. Inspect existing UIKit controllers, storyboards, Core Data models and SwiftUI wrappers before editing. Use read-only exploration or planning mode for uncertain or cross-cutting changes.

### During implementation

- Existing UI stays UIKit; new feature UI is SwiftUI. Reuse native components and the shared ledger and design tokens. No parallel implementation of the same business rule.
- Use focused file searches and read only relevant code. Delegate independent read-only research or test review to subagents when useful, but avoid multiple agents editing overlapping files or the project file.
- Use tools and permissions already available. Do not bypass approval mechanisms, install tools globally or connect new MCP servers without permission. Never send real ledger or receipt data to an external service.
- Ask the maintainer before destructive data changes, new paid dependencies, infrastructure, schema decisions outside the approved plan, or changes to product scope. Proceed independently on routine reversible edits within the agreed task.
- Review the actual diff, run relevant Xcode checks, and distinguish tool output from assumptions. Treat tool failures as blockers, not successes.

### Before ending a session

Update `TASKS.md` for verified completion only. Update `MEMORY.md` even if the session stopped before a task was complete. Record the branch, task ID, changed paths, decisions, tests actually run, outstanding risks, and a concrete resume step. Keep memory concise. Never store secrets or personal financial data. Do not rely solely on Claude's local auto-memory for repository continuity.

Do not duplicate the AGENTS rules in this file. Update AGENTS when shared behavior changes; update this file only for Claude-specific workflow.

Once you require to write a report, please refer to a folder named "Reports/" where all reports from previous phases are saved.