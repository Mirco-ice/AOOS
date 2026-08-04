# AOOS Workbench v1.0 — Progress

Tracks the full implementation of SPEC-001 (AOOS Workbench v1.0).
SPEC-001 is the single source of truth: `04_Workspace/Departments/Product/00_Planning/SPEC-001_AOOS_Workbench_v1.0.md`.
Gap analysis and the PR-by-PR roadmap live in `docs/PR39_vs_SPEC001.md` and `docs/SPEC001_Roadmap.md`.

Rule: one feature = one commit. After each commit: this file is updated,
`CHANGELOG.md` gains an entry, `flutter analyze` stays green.

## Phase 1 — Conversation Sidebar, Tabs, Workspace, Prompt, Streaming Output

- [x] Conversation Sidebar (left, grouped by Department) — from PR39
- [x] Conversation Tabs (browser-style `Board │ <dept> │ +`, state preserved per tab) — from PR39
- [x] Workspace (center conversation area) — from PR39
- [x] Prompt area (large multi-line input) — from PR39
- [x] Streaming Output — real `OllamaAdapter` streaming now wired into the Workspace
      (Model selector + Runtime boot context); mock remains the fallback when no
      model is available.

## Phase 2 — Markdown Rendering, Preview, Explorer Integration, Auto Save, Incremental Refresh

- [x] Auto Save: every completed run is written back to Runtime via `RuntimeWriter`
      as a timestamped report under `Reports/` (no manual Save step).
- [x] Explorer Incremental Refresh: a successful save selects + previews the new
      report through `RuntimeFolderService`/`MarkdownPreviewService`, so the
      Explorer tree and sidebar re-list automatically.
- [x] Mock agent now emits a unique `PR-<timestamp>` ID (was hardcoded).
- [x] Markdown rendering in conversation bubbles (headings/bold/code/lists/
      checklists/tables) — new `MarkdownView` widget, no new dependency.
- [x] Markdown Preview rendering — document tabs and bubbles render Markdown
      instead of raw text.

## Phase 3 — Model Selector, Properties Panel, Status, Recent, Session Restore

- [x] Model selector in the Workspace selector bar (`OllamaAdapter.fetchModels`)
- [x] Properties panel (right column, `RuntimePropertiesPanel` — parses the
      selected object's metadata via `RuntimeMetadataService`)
- [x] Recent conversations in the sidebar (most recently modified reports
      across Departments, derived from on-disk times)
- [ ] Conversation status indicators — pending
- [ ] Recent conversations / session restore — pending

## Phase 4 — Shortcuts, Context Menu, Drag Tabs, Collapse Sidebar, Performance

- [x] Keyboard shortcuts wired: Ctrl+N opens a new Conversation tab,
      Ctrl+R re-lists the Runtime, Ctrl+Enter dispatches from the prompt.
      Reuses the existing `WorkspaceKeyboardHandler`/`CommandManager`.
- [x] Sidebar collapse toggle + default 25/50/25 layout ratio
- [x] Drag-to-reorder tabs (ReorderableListView, active tab follows)
- [x] Performance: `MarkdownView` memoizes parsed spans per text/theme so
      streamed tokens and rebuilds do not re-parse unchanged content.

## UX Correction (PR49) — Conversation-First Workbench

- [x] Center panel is conversation-only: a completed agent run arrives as a
      chat bubble with a report attachment card (`📄 <report>` + Preview/Open).
      The Markdown body is never rendered inside the conversation.
- [x] Markdown Preview moved to the right column (Explorer → Preview →
      Properties); Document tabs remain the other allowed Markdown surface.
- [x] Board conversation bubbles render plain chat text (no `MarkdownView`).
- [x] `RuntimeWriter.prepareReportFile`: the report file is resolved when the
      run completes so the attachment renders immediately; the background
      auto-save writes to that exact file.
- [x] Conversation flow test updated to assert the attachment-card UX.

## Final

- [x] `flutter analyze` clean, `flutter test` green, `flutter build linux --release` OK
- [x] Report completion vs the ~90% SPEC-001 target
