# PR44 Report: Engineer Runtime

---
ObjectType: Report
ID: PR44
Department: Product
Status: Completed
---

## Work Report

PR44 establishes the **Engineer Runtime**: a set of engineering documents in
the AOOS Repository that let any new engineering Agent start working without
reading historical conversations.

Created the five standard documents under `docs/engineer/`:

| Document | Purpose |
| --- | --- |
| `START_HERE.md` | First document an engineering Agent reads: how to start, suggested reading order (Engineering Entry → WORKFLOW → RULES → standards → AGENTS.md → relevant PR report), Repository work scope, and a first-task checklist. |
| `WORKFLOW.md` | The complete workflow: 接工單 → 閱讀必要文件 → 修改程式 → 驗證 → 產生 Work Report → 交接, plus when to stop. |
| `WORK_REPORT_STANDARD.md` | Standard Work Report format: metadata header, the six required sections (Work Report/Summary, Modified Files, Validation, Known Issues, Next Recommendation, Handover), file naming, and quality rules (truthful, reproducible, complete). |
| `HANDOVER_STANDARD.md` | Standard handover content: 完成進度, 修改檔案, Known Issues, Next Recommendation; where the handover lives, and the handover rules (report files, no commits unless asked, state what is NOT done). |
| `ENGINEERING_RULES.md` | Engineering rules: Repository is the only work source, prefer existing Services, never create duplicate capabilities, Work Report is a required output, no Runtime redesign, no out-of-scope features, verify with `flutter analyze` + `flutter test`. |

Wired the Engineer Runtime into the existing entry points:

- `docs/Engineering_Entry.md` now directs engineering Agents to continue in
  the Engineer Runtime (`docs/engineer/START_HERE.md` first).
- `README.md` Documentation section links the Engineer Runtime entry.

The documents reflect the actual workflow and rules used by the Repository
(PR39–PR43): conversation-first workspace, official `RuntimeWriteService`
write entry, Work Report per task, no Runtime access, commits only on explicit
instruction.

## Modified Files

- `docs/engineer/START_HERE.md` — **NEW**
- `docs/engineer/WORKFLOW.md` — **NEW**
- `docs/engineer/WORK_REPORT_STANDARD.md` — **NEW**
- `docs/engineer/HANDOVER_STANDARD.md` — **NEW**
- `docs/engineer/ENGINEERING_RULES.md` — **NEW**
- `docs/Engineering_Entry.md` — added the Engineer Runtime continuation pointer
- `README.md` — added the Engineer Runtime entry link under Documentation

No Dart code, tests, or i18n assets were modified.

## Validation

- `flutter analyze` — 0 errors / 0 warnings / 3 info (all pre-existing:
  `runtime_service.dart:32`, `workspace_session.dart:6`,
  `runtime_write_service.dart:357`).
- `flutter test` — 22/22 passed (no test files touched).
- Acceptance checklist:
  - □ Engineer Runtime created (`docs/engineer/`)
  - □ A new engineering Agent can start working from the Repository documents
  - □ Work Report standard completed (`WORK_REPORT_STANDARD.md`)
  - □ Handover standard completed (`HANDOVER_STANDARD.md`)
  - □ `flutter analyze` passes
  - □ `flutter test` passes

## Known Issues

- The Engineer Runtime lives in `docs/engineer/` rather than inside the
  external user Runtime (which PR42 forbids reading). It is engineering
  documentation in the Repository, consistent with the "Repository is the only
  work source" rule.
- The documents describe current conventions; they must be kept in sync with
  future PR changes (same maintenance burden as any docs).
- 3 pre-existing `flutter analyze` info lints remain (not introduced here).

## Next Recommendation

- Dispatch a PR to validate the Engineer Runtime by onboarding: take a
  concrete future task (e.g. Mission lifecycle UI wiring) and run it
  end-to-end using only the Engineer Runtime documents.
- Keep the Engineer Runtime in sync whenever Engineering_Entry or a PR report
  changes structure.

## Handover

- Owner: AOOS Agent (opencode)
- Deliverables: `docs/engineer/*` (5 documents), Engineering_Entry and README
  pointers, this report (`docs/PR44-Report.md`).
- Completion progress: done and verified (analyze + test pass).
- No commits made (commits happen only on explicit instruction).
