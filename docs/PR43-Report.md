# PR43 Report: Runtime Service Unification

---
ObjectType: Report
ID: PR43
Department: Product
Status: Completed
---

## Work Report

PR43 confirms a single official Runtime write entry point and unifies all
callers onto it. No Runtime redesign, no new capabilities, no data-model
changes — only the write path is consolidated.

### Responsibilities found

| Entry | Role | Used by |
| --- | --- | --- |
| `RuntimeWriteService` | ChangeNotifier service: Mission report, Work Report (PR40), generic object; metadata serialization; Runtime Index refresh | `mission_service.dart` (Mission completion) |
| `RuntimeWriter` | Plain class: Agent conversation report (`PR-<ts>.md`); exact-file targeting + select/preview | `workspace_panel.dart` (chat auto-save), `workflow_service.dart` (manual Save) |

Both wrote Markdown under `04_Workspace/Departments/<dept>/Reports/` — the
duplicate capability reported in PR42.

### Decision

- **Official entry = `RuntimeWriteService`** — the stateful ChangeNotifier
  Service (naming convention), with metadata + index refresh, and the richer
  API (`writeReport` / `writeMissionReport` / `writeWorkReport` / `writeObject`).
- **`RuntimeWriter` → deprecated wrapper** — kept (never deleted), all methods
  delegate to `RuntimeWriteService.instance`.
- **New methods on the service:** `prepareReportFile(department)` (exact-file
  targeting for the conversation attachment card) and `writeReport(...)`
  (raw conversation-report write + auto select/preview), moved from
  `RuntimeWriter` unchanged in behavior.
- **All callers updated** to call `RuntimeWriteService.instance` directly:
  `workspace_panel.dart` (`prepareReportFile` + `writeReport`) and
  `workflow_service.dart` (`writeReport`). `mission_service.dart` already used
  the service.

### Retention reason

`RuntimeWriter` is not deleted because it is a public API referenced in
documentation and third-party/compat surface; the dispatch explicitly forbids
deletion. It is now a thin, clearly deprecated shim.

### Modification reason

The two write paths shared the same destination and filename space but had no
shared logic. Routing every write through one service removes the ambiguity
about which entry a caller should use.

### Compatibility strategy

- `RuntimeWriter` keeps its exact public signatures (`prepareReportFile`,
  `write`), so any existing caller still compiles and behaves identically.
- `RuntimeWriteService.writeReport` preserves the previous raw-markdown write
  behavior (no metadata wrap), the `PR-<timestamp>.md` naming, `flush: true`,
  and the auto select/preview side effects.
- `@Deprecated` annotations guide new code to the service; the wrapper itself
  is never deleted.

## Modified Files

- `lib/shared/services/runtime_write_service.dart` — official entry: added
  `prepareReportFile` and `writeReport`; class doc now declares it the single
  official Runtime write entry.
- `lib/shared/services/runtime_writer.dart` — now a `@Deprecated` wrapper that
  delegates both methods to `RuntimeWriteService.instance`.
- `lib/shared/widgets/workspace_panel.dart` — chat auto-save + attachment-file
  targeting now call `RuntimeWriteService.instance`.
- `lib/shared/services/workflow_service.dart` — manual Save now calls
  `RuntimeWriteService.instance.writeReport`.
- `docs/Engineering_Entry.md` — Write catalog now names
  `RuntimeWriteService` as the ONE official entry and `RuntimeWriter` as the
  deprecated wrapper; removed the "consolidate write paths" next-step.

## Validation

- `flutter analyze` — 0 errors / 0 warnings / 3 info (all pre-existing:
  `runtime_service.dart:32`, `workspace_session.dart:6`,
  `runtime_write_service.dart` `use_null_aware_elements`, unchanged).
- `flutter test` — 22/22 passed, including `conversation_flow_test.dart`
  (chat auto-save now flows through the official entry) and
  `work_report_test.dart` (Mission completion write path unchanged).
- Acceptance checklist:
  - □ Runtime Write has exactly one official entry (`RuntimeWriteService`)
  - □ All calls work (22/22 tests, both callers migrated)
  - □ `flutter analyze` passes
  - □ `flutter test` passes
  - □ Work Report complete

## Known Issues

- `RuntimeWriteService.writeReport` and `writeObject`/`writeMissionReport`/
  `writeWorkReport` still duplicate small write-boilerplate (resolve dir →
  serialize → write → refresh index). Not consolidated here — the task only
  unified the entry point, not the internals.
- `RuntimeWriter` remains in the codebase as a deprecated wrapper; it is
  intentional debt for compatibility.
- 3 pre-existing `flutter analyze` info lints remain (not introduced here).

## Next Recommendation

- A future cleanup order may fold `writeReport` into the shared write
  pipeline used by the Mission/Work-Report/object methods to remove the
  remaining boilerplate duplication.
- Remove `RuntimeWriter` entirely once no callers exist and the
  compatibility window is considered closed (delete is a separate, explicit
  order only).
- Next dispatch candidates: Mission lifecycle UI wiring, `boardFolder`
  alignment.

## Handover

- Owner: AOOS Agent (opencode)
- Deliverables: the four source-file changes above, `docs/Engineering_Entry.md`
  update, this report (`docs/PR43-Report.md`).
- No commits made (commits happen only on explicit instruction).
