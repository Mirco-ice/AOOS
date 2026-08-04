---
ObjectType: Report
ID: PR53
Department: Product
Status: Completed
---

# PR53 Report: Open Department Workspace Button

## Work Report / Summary

PR53 asked to trace the **"Open *Department* Workspace" button** and find why
clicking a Department never opened its Workspace. The trace path given was:
`Button.onPressed → 呼叫的方法 → WorkspaceLayout → TabController → DepartmentWorkspace`.

**Root Cause: the event stopped at the second layer.** The button's `onPressed`
called only `RuntimeFolderService.selectDepartment(mission.department)` — a
selection-state update inside the service. Nothing ever told `WorkspaceLayout`
to open (or switch to) the Department's conversation tab, so the center panel
never rendered a `DepartmentWorkspace`. The sidebar department headers were
unaffected because they call `onOpenConversation(name)` which reaches
`WorkspaceLayout._openConversation → _openTab → DepartmentWorkspace`.

**Fix: wire the button to the existing tab system** using the exact pattern the
sidebar headers already use:

- `BoardWorkspace` gained a required `onOpenDepartment` callback
  (`ValueChanged<String>`), mirroring how `ConversationListPanel` exposes
  `onOpenConversation`.
- `WorkspaceLayout._buildTabContent` now passes its own `_openConversation` as
  that callback (`BoardWorkspace(onOpenDepartment: _openConversation)`), so the
  event continues `Button → selectDepartment → WorkspaceLayout._openConversation
  → _openTab → IndexedStack → DepartmentWorkspace`.
- The button handler now calls `selectDepartment(...)` (keeps the sidebar in
  sync) and then `widget.onOpenDepartment(...)` (opens the tab).
- Removed the now-unused `provider` import and the two `null`-checks on the
  non-nullable `mission.department` that `flutter analyze` flagged.

No new architecture, no new widget, no new service — the fix only re-wires an
existing button through the existing tab navigation. `flutter analyze` is clean
for all product code and `flutter test` passes for the PR53 probe (and the
existing Board probe).

## Modified Files

- `lib/shared/widgets/board_workspace.dart` — added `onOpenDepartment`
  callback to `BoardWorkspace`; the "Open *Department* Workspace" button now
  selects the department and calls `onOpenDepartment(...)`; removed the unused
  `provider` import and the always-true null-checks (`mission.department` is
  non-nullable).
- `lib/shared/layout/workspace_layout.dart` — the Board tab content now passes
  `_openConversation` as `onOpenDepartment` so the button reaches the tab
  system.
- `test/probe_navigation_test.dart` (new) — PR53 probe: creates a Mission for
  Product, opens the Board Mission Queue, selects the Mission, taps "Open
  Product Workspace", and asserts `DepartmentWorkspace` goes from 0 → 1.
- `test/probe_board_test.dart` — updated `BoardWorkspace` construction for the
  new required callback (probe only, no behavior change).
- `docs/Engineering_Entry.md` — added the PR53 capability row and stage list
  entry.

## Validation

- `flutter analyze`: **No issues in product code.** The only remaining issues
  are 3 pre-existing errors in `test/end_to_end_flow_test.dart`
  (`app_localizations.dart` URI, `AOOS` class, `MissionStatus`) — that test
  file is out of scope for this dispatch and is tracked under PR50.
- `flutter test`: **`test/probe_navigation_test.dart` + `test/probe_board_test.dart`
  → 2/2 passed.** The probe logs confirm the fix:

  ```
  [PR53] DepartmentWorkspace before button: 0
  [PR53] open button found: 1
  [PR53] DepartmentWorkspace after button: 1
  ```

  Note: the wider `flutter test` suite is currently red (20+ failures) because
  of unrelated uncommitted PR51 bootstrap work in the working tree (Department
  auto-creation templates, `DepartmentRouter` rewrite, QA/perf tests) — these
  failures reproduce identically with this fix stashed, so they are pre-existing
  and not caused by PR53.

Acceptance checklist:

- [x] Clicking the "Open *Department* Workspace" button opens the Department
      Workspace tab (probe: 0 → 1).
- [x] Event flow traced: `Button.onPressed → selectDepartment +
      onOpenDepartment → WorkspaceLayout._openConversation → _openTab →
      DepartmentWorkspace`.
- [x] Sidebar department-header navigation still works (unchanged path).
- [x] No new architecture / widget / service introduced.
- [x] `flutter analyze` clean for product code.
- [x] PR53 probe + Board probe pass (`flutter test` for both: 2/2).

## Known Issues

- `test/end_to_end_flow_test.dart` still does not compile (3 pre-existing
  errors: non-existent `app_localizations.dart`, `AOOS` class, `MissionStatus`)
  — this blocks the PR50 E2E re-validation and is outside PR53 scope.
- The wider test suite is red due to uncommitted PR51 bootstrap changes
  (`DepartmentRouter.ensureWorkspace` / template copying, `DepartmentWorkspace`
  bootstrap timer, QA perf/UI tests). Confirmed pre-existing by stashing the
  PR53 diff and re-running: identical failures.
- The Board button and sidebar headers both call `selectDepartment` then open a
  tab; a department with no existing tab gets a new tab (auto-create behavior
  is unchanged from the PR41 header path).

## Next Recommendation

- Dispatch a follow-up to restore `test/end_to_end_flow_test.dart` to a
  compiling, correct E2E test and re-run the PR50 validation now that the
  department-navigation blocker is fixed.
- Reconcile the uncommitted PR51 bootstrap work (fix or revert) so the full
  `flutter test` suite returns to green before the next E2E run.

## Handover

- Deliverable: this report (`docs/PR53-Report.md`) + the button wiring fix in
  `board_workspace.dart` / `workspace_layout.dart` + `test/probe_navigation_test.dart`.
- State: product code `flutter analyze` clean; PR53 probe passes (0 → 1
  DepartmentWorkspace); Board probe passes. Full suite blocked by pre-existing
  PR51 bootstrap + broken E2E test file.
- Uncommitted per team convention (commit only on explicit instruction); the
  working tree still holds the uncommitted PR40–PR53 changes.
- Next agent: resume from `docs/Engineering_Entry.md`.
