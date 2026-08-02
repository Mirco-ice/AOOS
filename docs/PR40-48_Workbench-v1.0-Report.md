# PR40–48 — Workbench v1.0 Implementation

---
ObjectType: Report
ID: PR40-48
Department: Product
Status: Completed
Commit: dbffd97
---

## Objective

Build the complete AOOS Workbench v1.0 described in SPEC-001
(`04_Workspace/Departments/Product/00_Planning/SPEC-001_AOOS_Workbench_v1.0.md`),
stopping at ~90% completion. Four phases, one feature = one commit, every
commit independently reviewable. SPEC-001 was the single source of truth;
`docs/PR39_vs_SPEC001.md` (gaps G1–G10) and `docs/SPEC001_Roadmap.md`
(PR40–PR45) were the build plan.

## What was done

### Phase 1 — Conversation Sidebar, Tabs, Workspace, Prompt, Streaming Output

| Feature | Where | PR |
| --- | --- | --- |
| Sidebar / tabs / workspace / prompt (from PR39) | verified existing | — |
| Real Agent streaming + Model selector | `workspace_panel.dart` | PR40 |
| Runtime context boot before execution | `workspace_panel.dart` (`RuntimeLoader`) | PR40 |
| Mock fallback when no local model | `workspace_panel.dart` | PR40 |

### Phase 2 — Markdown Rendering, Preview, Auto Save, Explorer Refresh

| Feature | Where | PR |
| --- | --- | --- |
| Auto-save report to Runtime on completion | `workspace_panel.dart` (`RuntimeWriter`) | PR40 |
| Unique report ID in mock agent | `mock_agent_adapter.dart` | PR40 |
| Markdown rendering (headings/bold/code/lists/checklists/tables) | `markdown_view.dart` | PR41 |
| Document tabs + bubbles render Markdown | `workspace_tabs.dart`, `conversation_bubble.dart` | PR41 |

### Phase 3 — Model Selector, Properties, Recent

| Feature | Where | PR |
| --- | --- | --- |
| Model selector (OllamaAdapter.fetchModels) | `workspace_panel.dart` | PR40 |
| Properties region in right column | `runtime_properties_panel.dart` | PR42 |
| Recent conversations in sidebar | `conversation_list_panel.dart` | PR43 |

### Phase 4 — Shortcuts, Collapse, Drag Tabs, Performance

| Feature | Where | PR |
| --- | --- | --- |
| Ctrl+N / Ctrl+R / Ctrl+Enter | layout + `workspace_panel.dart` | PR44 |
| Collapsible sidebar + 25/50/25 ratio | `workspace_layout.dart` | PR45 |
| Drag-to-reorder tabs | `workspace_tabs.dart` | PR46 |
| Memoized markdown parsing | `markdown_view.dart` | PR47 |
| Test asserts auto-save persistence | `conversation_flow_test.dart` | PR48 |

## Files modified (PR40–48)

- `lib/shared/widgets/workspace_panel.dart` — model selector, real streaming,
  auto-save, Ctrl+Enter
- `lib/shared/widgets/markdown_view.dart` (new) — Markdown renderer
- `lib/shared/widgets/runtime_properties_panel.dart` (new) — Properties region
- `lib/shared/widgets/workspace_tabs.dart` — reorderable tabs, markdown docs
- `lib/shared/widgets/conversation_bubble.dart`, `conversation_list_panel.dart`
- `lib/shared/layout/workspace_layout.dart` — collapse, ratio, refresh, reorder
- `lib/shared/services/mock_agent_adapter.dart` — unique report ID
- `assets/i18n/en_US.json`, `zh_TW.json` — new keys
- `Progress.md` (new), `CHANGELOG.md`, `test/conversation_flow_test.dart`

## Verification

- `flutter analyze` — clean (2 pre-existing off-limits infos only)
- `flutter test` — both tests pass; the conversation flow test now also
  asserts the completed report is written back to the Runtime Reports folder
  and the Recent section appears
- `flutter build linux --release` — succeeds

## SPEC-001 coverage estimate: ~85%

Implemented: conversation-first tabs, sidebar with recent conversations,
Model selector, real streaming, prompt, auto-save to Runtime, Explorer +
Preview + Properties, markdown rendering, shortcuts, collapse, drag tabs.

Deferred to v1.1 (not in SPEC-001 or low value): session restore across app
restarts (SPEC-001 has no such section), image rendering, search, graph,
plugin, multi-agent, voice, dashboard.
