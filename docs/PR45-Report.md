# PR45 Report: Department Mission Workflow

---
ObjectType: Report
ID: PR45
Department: Product
Status: Completed
---

## Work Report

PR45 wires the Department Mission Workflow end to end so a Department can
process a Mission and the Board can see the final status. The state machine
already existed in `MissionService` (Assigned → Running → Review → Completed);
this PR connects it to the Department surface and the report flow.

### Flow (as implemented)

```
Board → Create Mission (Assigned)
    ↓
Department receives Mission
    ↓ Accept (acceptMission) → Running
    ↓ Working (chat execution; report auto-saved to <dept>/Reports/)
    ↓ Submit Work Report (markReview, with the saved report path) → Review
    ↓ Board review → Complete (completeMission) → Completed
    ↓ auto: Mission report + structured Work Report written to Runtime
```

### What was done

- **Department Mission card** (`department_workspace.dart`): the Department
  Workspace now shows its latest Mission with live status and the
  department-side actions:
  - Assigned → **Accept Mission** button (`acceptMission` → Running)
  - Running → **Submit Work Report** button, enabled once a chat run has
    produced a saved report (`markReview` with the report path → Review);
    before a report exists it shows a "produce a report first" hint
  - Review → "Awaiting Board review" status
  - Completed → shown as Completed
- **Chat → Mission link** (`workspace_panel.dart`): added an `onReportSaved`
  callback, fired when a completed run's report has been written back to the
  Runtime. `DepartmentWorkspace` uses it to enable Submit Work Report.
- **Board visibility**: the Board already shows the Mission Queue grouped by
  status (Assigned / Running / Review / Completed) and the "Mark Completed"
  action for Review missions — this already reflects every department action
  (the queue listens to `MissionService`). Fixed a latent defect it exposed.
- **Latent defect fix** (`board_workspace.dart` `_QueueMissionTile`): the
  queue's `ListTile` used `selectedTileColor` while wrapped in the collapsible
  section's colored `Container`, which violates Flutter's
  "ListTile inside a ColoredBox" assertion the moment any mission exists.
  Wrapped the tile in `Material(color: Colors.transparent)` so the queue
  renders correctly.
- **i18n**: added `submit_work_report` and `produce_report_first`
  (en_US + zh_TW). Reused existing `accept_mission`, `no_mission_department`,
  `saved_awaiting_review`, `status_*` keys.
- No Runtime redesign: `MissionService` API and `MissionStatus` are unchanged;
  Missions stay session-local; the Work Report auto-creation on completion is
  unchanged (PR40).

## Modified Files

- `lib/shared/widgets/department_workspace.dart` — Department Mission card
  (status + Accept / Submit Work Report actions) between the entry section and
  the chat; `_handleReportSaved` wired to `WorkspacePanel.onReportSaved`.
- `lib/shared/widgets/workspace_panel.dart` — new `onReportSaved` callback,
  fired after a successful Runtime report save.
- `lib/shared/widgets/board_workspace.dart` — `_QueueMissionTile` wrapped in
  `Material` to satisfy the Flutter ListTile/ColoredBox assertion.
- `assets/i18n/en_US.json`, `zh_TW.json` — `submit_work_report`,
  `produce_report_first`.
- `test/mission_flow_test.dart` — **NEW** end-to-end Department Mission
  workflow test.
- `docs/Engineering_Entry.md` — added the PR45 capability and updated the
  next-direction list.

## Validation

- `flutter analyze` — 0 errors / 0 warnings / 3 info (all pre-existing:
  `runtime_service.dart:32`, `workspace_session.dart:6`,
  `runtime_write_service.dart:357`).
- `flutter test` — 23/23 passed, including the new `mission_flow_test.dart`
  which drives the full flow on a real temp Runtime fixture:
  1. Board creates a Mission (Assigned) for Product.
  2. Department Workspace shows the Mission as Assigned.
  3. Accept → Running.
  4. Chat run produces and auto-saves a report; Submit Work Report enabled.
  5. Submit → Review (mission carries the saved report path).
  6. `completeMission` → Completed; Mission report and `WorkReport-*` file are
     written to `Product/Reports/`.
  7. Board queue shows Completed.
- Acceptance checklist:
  - □ Mission can be created (Board BOD → `createMission`)
  - □ Department can accept (`acceptMission` via the Mission card)
  - □ Status updates correctly (Assigned → Running → Review → Completed)
  - □ Work Report auto-created on completion
  - □ Board sees Completed (Mission Queue)
  - □ `flutter analyze` passes
  - □ `flutter test` passes

## Known Issues

- Missions are still session-local; a Mission created in one app run is not
  loaded from the Runtime on the next run (no persistence). The Board's
  create flow requires the BOD discussion + approval before a Mission can be
  created.
- `completeMission` may fail (returns false) when the Runtime write fails; the
  Mission still becomes Completed by design but no Work Report is written in
  that case.
- 3 pre-existing `flutter analyze` info lints remain (not introduced here).

## Next Recommendation

- Persist Missions to the Runtime (dispatch a dedicated work order) so the
  queue survives restarts and departments can pick up real missions.
- Let the Board cancel missions (Cancelled status exists but has no UI).
- The `boardFolder` path alignment (`RuntimeFolderService`) remains open.

## Handover

- Owner: AOOS Agent (opencode)
- Deliverables: the code changes above, `test/mission_flow_test.dart`,
  `docs/Engineering_Entry.md` update, this report (`docs/PR45-Report.md`).
- Completion progress: done and verified (23/23 tests, analyze clean of new
  issues).
- No commits made (commits happen only on explicit instruction).
