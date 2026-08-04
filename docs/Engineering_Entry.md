# AOOS — Engineering Entry

> **Engineering onboarding for Agents working in the AOOS Repository.**
> Read this document first. It tells you what AOOS is, how the Repository is
> organized, how to work, and what stage the project is at.
>
> **Engineering Agents:** after this entry, continue in the **Engineer
> Runtime** — read `docs/engineer/START_HERE.md` (first document), then
> `docs/engineer/WORKFLOW.md`, `docs/engineer/ENGINEERING_RULES.md`,
> `docs/engineer/WORK_REPORT_STANDARD.md` and
> `docs/engineer/HANDOVER_STANDARD.md`.

---

## 1. Project Overview

AOOS (AI Organization Operating System) is a Flutter desktop workbench for
operating an AI organization through a single, shared **Runtime**.

The three-layer architecture (see [AGENTS.md](../AGENTS.md)):

```
Runtime   ← Single Source of Truth (user-owned Markdown, outside this repo)
    ↓
Workbench ← Presentation layer, dispatches work (this Repository)
    ↓
Agent     ← Execution engine, reads Runtime, produces Markdown reports
```

The **Runtime is not part of this Repository**. It is a private, user-owned,
Markdown-based data store that the Workbench opens from disk. AOOS never
duplicates Runtime data; it only reads, previews, and writes reports back into
it.

### Completed capabilities

| Capability | Status | Where |
| --- | --- | --- |
| Conversation-first Workspace (sidebar groups by Department, tabbed center: Board / Conversation / Document) | Done (PR39) | `lib/shared/layout/workspace_layout.dart`, `lib/shared/widgets/workspace_tabs.dart` |
| Report auto-save + attachment cards (chat executes Agent, report saved to Department Reports) | Done (PR39) | `lib/shared/services/runtime_writer.dart`, `lib/shared/widgets/workspace_panel.dart` |
| Runtime Write (Mission report, Work Report, generic object) | Done (PR40) | `lib/shared/services/runtime_write_service.dart` |
| Work Report System (auto Work Report on Mission completion) | Done (PR40) | `lib/shared/services/work_report_builder.dart`, `mission_service.dart` |
| Department Workspace (uniform entry: `START_HERE.md` → `README.md`, chat below) | Done (PR41) | `lib/shared/widgets/department_workspace.dart`, `lib/shared/services/department_router.dart` |
| Department Mission Workflow (Board creates → Department accepts → working → submit report → review → Board completes; Work Report auto-created) | Done (PR45) | `lib/shared/services/mission_service.dart`, `lib/shared/widgets/board_workspace.dart`, `lib/shared/widgets/department_workspace.dart` |
| Department Inbox (per-department Mission Queue: Assigned / Running / Review / Completed, live updates, Accept / Continue / Open) | Done (PR47) | `lib/shared/widgets/department_workspace.dart`, `lib/shared/widgets/workspace_panel.dart` |
| Board Mission Assignment (formal dispatch form: Title / Department / Description; Mission joins Board Queue + Department Inbox live) | Done (PR48) | `lib/shared/widgets/board_workspace.dart` |
| Mission Persistence (Missions saved as Runtime objects; auto-loaded on Runtime selection; status / department / report path survive restarts) | Done (PR49) | `lib/shared/services/mission_service.dart` |
| Department Navigation (sidebar headers AND the Board "Open *Department* Workspace" button open the Department Workspace tab) | Done (PR53) | `lib/shared/layout/workspace_layout.dart`, `lib/shared/widgets/board_workspace.dart` |
| Runtime open / validation / index | Done | `lib/shared/services/runtime_loader_service.dart` |
| Runtime Explorer + Markdown Preview + Properties (right panel) | Done | `lib/shared/widgets/runtime_explorer.dart`, `runtime_preview_panel.dart` |
| Runtime Guard, Metadata, Relations | Done | `lib/shared/services/runtime_guard_service.dart`, `runtime_metadata_service.dart`, `runtime_relation_service.dart` |
| Board Workspace + session Mission lifecycle | Done | `lib/shared/widgets/board_workspace.dart`, `mission_service.dart` |
| Model integration (Ollama + Mock) | Done | `lib/shared/services/model_service.dart`, `ollama_adapter.dart`, `mock_agent_adapter.dart` |
| Localization (en_US / zh_TW) | Done | `assets/i18n/`, `lib/shared/localization/` |

---

## 2. Repository Structure

```
aoos_workbench/
├── AGENTS.md                 ← AOOS Constitution (architecture, responsibilities, coding rules)
├── README.md                 ← Project overview (product-facing)
├── docs/                     ← Architecture, PR reports, roadmap, engineering docs
├── assets/i18n/              ← en_US.json / zh_TW.json (all UI strings)
├── lib/
│   ├── main.dart             ← Entry point
│   ├── app.dart              ← Provider setup, MaterialApp, home = WorkspaceLayout
│   ├── core/                 ← constants, routing, theme
│   ├── features/             ← legacy feature pages (mostly superseded by shared workspace)
│   ├── runtime/              ← legacy in-memory Runtime model/repository (mock-data era)
│   ├── services/             ← app_service.dart
│   └── shared/
│       ├── framework/        ← CommandManager, keyboard handler, page controller, context
│       ├── layout/           ← WorkspaceLayout (three-panel shell)
│       ├── localization/     ← LocalizationService
│       ├── models/           ← Mission, Office, NavigationItem, WorkspaceSession
│       ├── services/         ← ACTIVE services (see catalog below)
│       └── widgets/          ← ACTIVE UI widgets (see catalog below)
├── test/                     ← Widget + unit tests (7 files)
└── linux/                    ← Linux desktop runner
```

### Service catalog (`lib/shared/services/`)

- **Runtime:** `runtime_folder_service.dart` (paths + selection), `runtime_loader_service.dart` (open/validate/index), `runtime_loader.dart` (BootPlan / boot log), `runtime_boot_engine.dart` (root `START_HERE.md` parsing), `board_runtime_loader.dart` (Board context boot)
- **Write:** `runtime_write_service.dart` — **the ONE official Runtime write
  entry** (`writeReport`, `writeMissionReport`, `writeWorkReport`,
  `writeObject`); `runtime_writer.dart` — deprecated wrapper delegating to the
  service (kept for compatibility, do not use in new code);
  `work_report_builder.dart` (Work Report sections)
- **Domain:** `mission_service.dart`, `workflow_service.dart`, `department_router.dart`, `department_snapshot_service.dart` (`Current.md`), `office_service.dart`, `workspace_session_service.dart`
- **Presentation:** `markdown_preview_service.dart`, `runtime_metadata_service.dart`, `runtime_relation_service.dart`, `runtime_guard_service.dart`
- **Agent:** `agent_adapter.dart`, `model_service.dart`, `ollama_adapter.dart`, `mock_agent_adapter.dart`

### Widget catalog (`lib/shared/widgets/`)

- **Shell:** `workspace_layout.dart`, `workspace_tabs.dart` (Board/Conversation/Document tabs), `conversation_list_panel.dart` (left sidebar), `runtime_explorer.dart`, `runtime_preview_panel.dart`, `runtime_properties_panel.dart`
- **Workspaces:** `board_workspace.dart` (Board + Missions), `workspace_panel.dart` (chat + execute + report attachments), `department_workspace.dart` (entry doc + chat)
- **Rendering:** `markdown_view.dart` (lightweight Markdown → `SelectableText.rich`), `conversation_bubble.dart`

### Tests (`test/`)

- `conversation_flow_test.dart` — PR39 end-to-end conversation flow (real temp Runtime fixture)
- `department_workspace_test.dart` — PR41 START_HERE / README entry + Board unaffected
- `work_report_test.dart` — PR40 Work Report builder + completeMission write
- `qa_workbench_test.dart`, `widget_test.dart`, `probe_*_test.dart` — QA / overflow probes

---

## 3. Development Workflow

AOOS follows the constitution cycle: **Analyze → Run → Verify → Stop**.

1. **Receive the work order (派工單).** Each PR has a dispatch spec with
   background, goals, work items, and an acceptance checklist.
2. **Explore first.** Read the referenced files, the relevant PR report in
   `docs/`, and the service/widget catalog. Prefer existing Services.
3. **Modify.** Touch only the files the task requires. Small task, small
   commit. Never redesign the Runtime, never duplicate data models, never
   introduce another workflow system.
4. **Verify.** Always run:
   - `flutter analyze`
   - `flutter test`
   Add a focused test when the task changes behavior (fixtures built inside
   `tester.runAsync` — see the existing test files).
5. **Write the Work Report.** Every task ends with a Markdown report:
   `Summary`, `Modified Files`, `Validation`, `Known Issues`, `Next
   Recommendation`, `Handover`. Save it under `docs/` (e.g.
   `docs/PR42-Report.md`).
6. **Handover.** Report modified files and stop. Do not commit unless the
   dispatch explicitly asks for a commit.

---

## 4. Working Rules

- **Only modify the AOOS Repository.** Never read or modify Runtime-1.0,
  Runtime-1.1, or any folder outside this Repository.
- **Runtime is the only source of truth.** Workbench never duplicates Runtime
  data; Markdown belongs to the Runtime.
- **Prefer extending existing Services.** If a capability exists, extend it.
- **Never create duplicate capabilities.** Before adding a service/widget,
  check the catalogs above. If a duplicate is discovered, record it in the
  Work Report instead of refactoring.
- **Never redesign the Runtime.** No new data models, no new workflow system.
- **Never add features outside the dispatch.** Documentation/cleanup work
  orders do not add features.
- **Report modified files after every task.** Then stop.

---

## 5. Current Stage

**Foundation Stage 1 is complete.**

Completed PRs:

- **PR39** — Conversation-first Workbench: conversation tabs, report
  attachment cards, auto-save to Department Reports.
- **PR40** — Work Report System: `RuntimeWriteService` + `WorkReportBuilder`,
  automatic Work Report on Mission completion.
- **PR41** — Department Workspace: uniform department entry
  (`START_HERE.md` → `README.md`) + chat below; department headers clickable.
- **PR45** — Department Mission Workflow: Board creates a Mission, the
  Department accepts (Assigned → Running), submits its Work Report
  (Running → Review), and the Board completes it (Review → Completed) with an
  auto-created Work Report.
- **PR47** — Department Inbox: every Department shows its own Mission Queue
  (Assigned / Running / Review / Completed) with live updates and direct
  Accept / Continue / Open actions, wiring only the existing Mission flow.
- **PR48** — Board Mission Assignment: the Board gets a formal dispatch form
  (Mission Title / Department / Description). Creating a Mission wires only
  `MissionService.createMission`; the Mission appears in the Board Queue and
  the Department Inbox immediately (both listen to the same service).
- **PR49** — Mission Persistence: Missions are saved to the Runtime as Markdown
  objects (`ObjectType: Mission` under `02_Objects/Missions/`) on every
  mutation and re-loaded automatically whenever the Runtime root is selected,
  so status, department and report path survive restarts.
- **PR53** — Department Navigation: the Board's "Open *Department* Workspace"
  button previously stopped at `selectDepartment()` and never opened a tab; it
  is now wired through `WorkspaceLayout._openConversation` so both the sidebar
  headers and the button open the Department Workspace tab.

Next direction (proposed, not yet dispatched):

- Align `RuntimeFolderService.boardFolder` with the real Runtime layout.

---

## Quick Start

```bash
flutter pub get
flutter analyze          # must pass (0 issues since PR46)
flutter test             # must pass
flutter run -d linux     # run the desktop workbench
```
