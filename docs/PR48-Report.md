---
ObjectType: Report
ID: PR48
Department: Product
Status: Completed
---

# PR48 Report: Board Mission Assignment

## Work Report / Summary

PR48 asked for a formal Mission Assignment interface on the Board: the Board
dispatches a Mission with at least a Title, Department and Description, and the
Mission joins the Department Inbox and the Board Queue immediately — with no
refresh, no new Mission model, and no Mission Flow changes.

**Result: completed.** The Board Workspace now renders a dedicated
"Mission Creation" panel (below Board Decisions, above the Mission Queue) with
a full dispatch form:

- **Mission Title** (required, validated with `enter_mission_title`)
- **Department** (required dropdown from `RuntimeFolderService.departments`,
  validated with `select_department_for_mission`)
- **Mission Description** (multi-line)

The **Create Mission** button wires only the existing
`MissionService.createMission({title, description, department})`. Because the
Board Queue (`_queueBody`) and the Department Inbox (`_DepartmentInbox`) both
listen to `MissionService.instance` via `ListenableBuilder`, the new Mission
appears in both immediately — zero Department-side changes were needed. The
form clears on success and shows the existing `mission_created` snackbar.

The collapsible sections region (Decisions / Mission Creation / Queue / Status)
was also made scrollable so the extra panel cannot overflow the Board on short
windows; the Board Conversation still gets the majority of the vertical space.

## Modified Files

- `lib/shared/widgets/board_workspace.dart` — added the Mission Assignment
  state (`_assignTitleController`, `_assignDescriptionController`,
  `_assignDepartment`), `_createMissionFromAssignment()`, and `_assignmentBody`
  form; rendered the four collapsible panels inside a scrollable `Flexible`
  region so the Board never overflows on short windows. Added `key` support to
  `_LabeledDropdown` (used by the new Department dropdown).
- `test/board_assignment_test.dart` (new) — 1 test covering the full dispatch
  flow: fill Title / pick Department / fill Description / Create; asserts the
  Mission is created (Assigned, Product), appears in the Board Queue, and
  appears in the Department Inbox with no refresh.
- `docs/Engineering_Entry.md` — added the PR48 capability row and stage list
  entry.

## Validation

- `flutter analyze`: **No issues found** (0 error / 0 warning / 0 info).
- `flutter test`: **27/27 passed** (1 new PR48 test + existing 26, including
  the unchanged PR45 `mission_flow_test.dart`, PR47 `department_inbox_test.dart`,
  and the Board overflow probes).

Acceptance checklist:

- [x] Board can create a Mission with Title, Department, Description.
- [x] Mission joins the Board Queue immediately (live, no refresh).
- [x] Mission joins the Department Inbox immediately (live, no refresh).
- [x] Title and Department are validated with clear messages.
- [x] No new Mission model, no Mission Flow changes, no Runtime changes.
- [x] `flutter analyze` passes.
- [x] `flutter test` passes.

## Known Issues

- Missions are session-local (in-memory `MissionService`); the new dispatch
  form shares the same session-local lifecycle as the BOD flow.
- The dispatch form reuses the existing `mission_creation` i18n title; the
  BOD-approval form inside Board Decisions is unchanged.
- No priority selector on the dispatch form (defaults to `normal` via
  `createMission`); priority remains available through the BOD-approval path.

## Next Recommendation

- Consider surfacing a priority selector on the dispatch form now that the
  Department Inbox also exists (priority is already stored on `Mission`).
- Persist Missions to the Runtime so dispatched Missions survive restarts
  (currently session-local, matching the Board and the Inbox).

## Handover

- Deliverable: this report (`docs/PR48-Report.md`) + the Board Mission
  Assignment form + scrollable Board panels + `board_assignment_test.dart`.
- State: `flutter analyze` clean, `flutter test` 27/27, PR45/PR47 flows intact.
- Uncommitted per team convention (commit only on explicit instruction); the
  working tree still holds the uncommitted PR40–PR48 changes.
- Next agent: resume from `docs/Engineering_Entry.md`.
