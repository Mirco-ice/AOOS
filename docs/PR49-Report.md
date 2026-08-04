---
ObjectType: Report
ID: PR49
Department: Product
Status: Completed
---

# PR49 Report: Mission Persistence

## Work Report / Summary

PR49 asked to persist Missions into the AOOS Runtime so that no work is lost
when AOOS closes: Mission Save + Mission Load, automatic reload of all Missions
on startup, Board Queue and Department Inbox staying consistent, and Mission
Status / Department / Report Path surviving restarts — without a new Mission
model, new UI, Runtime refactor, Work Report change or new workflow.

**Result: completed.** `MissionService` now persists every Mission as a
Markdown Runtime object and re-loads it automatically:

- **Save** — every mutation (`createMission`, `acceptMission`, `markReview`,
  `completeMission`, `completeMissionLegacy`) writes the full Mission set to
  `<Runtime Root>/02_Objects/Missions/<ID>.md` using the existing
  `RuntimeMetadataService` (the standard `---` metadata block with
  `ObjectType: Mission`). Status, Department, Priority, Creator, Workspace,
  Report Path, Created and Completed dates are stored in metadata; the
  description is the body.
- **Load** — `loadMissions()` scans that folder, parses each object back into a
  `Mission` (falling back to Assigned for unknown status labels), restores
  Mission Status / Department / Report Path verbatim, and continues the
  `M-<n>` numbering from the highest loaded ID.
- **Automatic reload on startup** — `MissionService` listens to
  `RuntimeFolderService`; whenever the Runtime root is selected or re-opened
  (the folder picker is the only entry point into a Runtime), `_onFolderChanged`
  triggers `loadMissions()`. Because both the Board Queue and the Department
  Inbox listen to `MissionService.instance`, they render the restored Missions
  with no refresh.

No new data model was added (`Mission` is reused unchanged), no UI was touched,
no Runtime structure was refactored (`02_Objects/` already exists and the
persisted files reuse the established `RuntimeMetadataService`), and the
Work Report flow was not modified.

## Modified Files

- `lib/shared/services/mission_service.dart` — added `missionsFolder`
  constant, `loadMissions()`, `_save()`, `_readMissionFile()`,
  `_statusFromLabel()`, `_numberOf()` and the `RuntimeFolderService` listener
  `_onFolderChanged()`; every mutating method now persists after updating state;
  `reset()` (test-only) also forgets the loaded root so re-selecting a Runtime
  triggers a fresh reload.
- `test/mission_persistence_test.dart` (new) — 2 tests: (1) unit round-trip
  verifying saved files, full field restore (status / department / report path)
  and numbering continuation after a simulated restart; (2) widget test driving
  a real restart (reset + re-select Runtime) and asserting the Board Queue and
  the Department Inbox both show the restored Missions consistently.
- `docs/Engineering_Entry.md` — added the PR49 capability row and stage list
  entry.

## Validation

- `flutter analyze`: **No issues found** (0 error / 0 warning / 0 info).
- `flutter test`: **29/29 passed** (2 new PR49 tests + existing 27, including
  PR45/PR47/PR48 flows and the Board overflow probes).

Acceptance checklist:

- [x] Mission can be saved (every mutation writes a Runtime object).
- [x] AOOS restart auto-restores Missions (re-selecting the Runtime reloads
      them).
- [x] Board Queue consistent after reload (shows restored Missions).
- [x] Department Inbox consistent after reload (shows restored Missions).
- [x] Mission Status / Department / Report Path are preserved.
- [x] No new Mission model (existing `Mission` reused), no new UI, no Runtime
      refactor, no Work Report change, no new workflow.
- [x] `flutter analyze` passes.
- [x] `flutter test` passes.

## Known Issues

- Missions are persisted only when a Runtime root is selected; with no Runtime
  open, Missions remain session-local (same as before).
- Persisted Mission files live under `02_Objects/Missions/`; they are not
  scanned into the `RuntimeLoaderService` index (loader scans Board/Objects/
  Departments/Reports only), so they do not clutter the Explorer.
- `completeMission` may fail the Runtime write (returns false) but still marks
  the Mission Completed and persists that state; no Work Report is written in
  that failure case (unchanged behavior).
- Mission files are written synchronously per mutation (small files, same
  process); no conflict detection for externally edited Mission objects.

## Next Recommendation

- Index persisted Mission objects in the Runtime Explorer so they are
  discoverable as first-class Runtime objects (currently stored but not
  listed).
- Add a `Cancelled` action to the Board now that cancelled state would also
  survive restarts.
- The `boardFolder` path alignment (`RuntimeFolderService`) remains open.

## Handover

- Deliverable: this report (`docs/PR49-Report.md`) + Mission persistence in
  `mission_service.dart` + `test/mission_persistence_test.dart` +
  `docs/Engineering_Entry.md` update.
- State: `flutter analyze` clean, `flutter test` 29/29, PR45/PR47/PR48 flows
  intact.
- Uncommitted per team convention (commit only on explicit instruction); the
  working tree still holds the uncommitted PR40–PR49 changes.
- Next agent: resume from `docs/Engineering_Entry.md`.
