---
ObjectType: Report
ID: PR47
Department: Product
Status: Completed
---

# PR47 Report: Department Inbox

## Work Report / Summary

PR47 asked for a Department Inbox: each Department gets its own Mission
Queue showing Assigned / Running / Review / Completed, updating in real time
when a Mission changes status, and letting the Department act directly
(Accept / Open / Continue) — without rebuilding the Mission Flow, without
Runtime, Mission Status, Work Report, Board Workflow or data-model changes.

**Result: completed.** The Department Workspace now renders a per-department
Inbox (PR47) instead of the PR45 single latest-Mission card. It groups every
Mission assigned to the Department under the four status headers, driven by
`ListenableBuilder` on the existing `MissionService.instance`, so status
changes are reflected live. The existing PR45 Mission flow is wired unchanged:

- Assigned → **[Accept Mission]** (`acceptMission`)
- Running → **[Continue]** (focuses the chat composer to keep working) and
  **[Submit Work Report]** once a report has been produced (`markReview`)
- Review → awaiting Board review, **[Open]** the submitted report
- Completed → **[Open]** the final report

Only UI wiring was added; no new data model, no MissionStatus change, no
Runtime/Board/Work Report modification. The PR45 test (`mission_flow_test.dart`)
continues to pass unchanged, and 3 new PR47 tests cover the Inbox.

## Modified Files

- `lib/shared/widgets/department_workspace.dart` — replaced `_MissionSection`
  (latest-Mission card) with `_DepartmentInbox` (full per-department queue,
  four status groups, empty-state per group) + `_MissionTile` (row with
  Accept / Continue / Open / Submit actions per status); added composer
  `FocusNode` and `onContinue` wiring.
- `lib/shared/widgets/workspace_panel.dart` — added optional `inputFocusNode`
  parameter attached to the composer so "Continue" can focus the chat.
- `lib/shared/services/mission_service.dart` — added `@visibleForTesting
  reset()` (test isolation only; no runtime behavior change).
- `assets/i18n/en_US.json`, `assets/i18n/zh_TW.json` — added
  `department_inbox`, `continue_mission`.
- `test/department_inbox_test.dart` (new) — 3 tests: Assigned visible +
  group updates, Running→Review→Completed live flow, direct Open of the
  Mission report.
- `docs/Engineering_Entry.md` — added the PR47 capability row and stage list
  entry.

## Validation

- `flutter analyze`: **No issues found** (0 error / 0 warning / 0 info).
- `flutter test`: **26/26 passed** (3 new PR47 Inbox tests + existing 23,
  including the unchanged PR45 `mission_flow_test.dart`).

Acceptance checklist:

- [x] Department can see Assigned Missions (Inbox lists all, grouped).
- [x] Running updates in real time (live `ListenableBuilder` on
      `MissionService.instance`).
- [x] Review updates in real time.
- [x] Completed updates in real time.
- [x] Mission can be opened directly (Open opens the report in a Document tab).
- [x] `flutter analyze` passes.
- [x] `flutter test` passes.
- [x] No Runtime / Mission Status / Work Report / Board Workflow / data-model
      changes; only existing flow wired.

## Known Issues

- Missions are session-local (in-memory `MissionService`); the Inbox shows
  only this session's Missions, like the Board queue.
- "Continue" focuses the chat composer; it does not auto-scroll or open a new
  Mission-specific tab.
- `MissionService.reset()` is test-only and does not reset any Runtime state.
- Work Reports PR39–PR46 remain immutable historical records; PR47's report
  follows the current standard.

## Next Recommendation

- Persist Missions to the Runtime so the Inbox survives restarts (currently a
  session-local workflow, matching the Board).
- Consider surfacing Mission priority in the Inbox rows (priority is already
  stored on `Mission`).

## Handover

- Deliverable: this report (`docs/PR47-Report.md`) + the Inbox UI +
  `inputFocusNode` wiring + `mission_service.reset()` + i18n keys + tests.
- State: `flutter analyze` clean, `flutter test` 26/26, PR45 flow intact.
- Uncommitted per team convention (commit only on explicit instruction); the
  working tree still holds the uncommitted PR40–PR47 changes.
- Next agent: resume from `docs/Engineering_Entry.md`.
