# Changelog

All notable changes to AOOS are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [Unreleased]

### Added

- Runtime Explorer
- Runtime Guard
- Department Snapshot
- Runtime Metadata
- Runtime Relations

### In Progress

- Mission System
- Runtime Objects
- Board Decision Workflow

### v1.0 (SPEC-001) — in progress

- Workspace Model selector: runs the Department task against a real local
  Ollama model with Runtime-boot context; falls back to the Mock Agent when no
  model is available.
- Auto Save: every completed run is written back to Runtime as a timestamped
  report under `Reports/` (Explorer + sidebar refresh automatically).
- Mock agent emits a unique `PR-<timestamp>` report ID.
- Markdown rendering (`MarkdownView`): AI output, document tabs and the
  Board/Department bubbles render headings, bold/italic/code, fenced code
  blocks, lists, checklists and tables. No new dependency.
- Properties panel: the right column now has Explorer + Properties regions,
  showing the parsed metadata of the selected Runtime Object.
- Recent conversations: the sidebar lists the most recently modified reports
  across every Department (derived from on-disk times).
- Keyboard shortcuts: Ctrl+N opens a new Conversation tab, Ctrl+R re-lists the
  Runtime, Ctrl+Enter dispatches the task from the prompt area.
- Collapsible left sidebar: collapses to a narrow rail; default panel ratio is
  now 25/50/25 (SPEC-001 §4).
- Drag-to-reorder browser tabs (the active tab follows the dragged tab).
- Performance: MarkdownView memoizes parsed spans so rebuilds and streamed
  tokens do not re-parse unchanged content.
- Conversation flow test now verifies auto-save: the completed run is written
  back to the Runtime Reports folder and the Recent sidebar section appears.
- `docs/PR40-48_Workbench-v1.0-Report.md`: full v1.0 implementation report.
- Conversation-first UX correction (PR49): the center panel is conversation-only
  — a completed agent run arrives as a chat bubble with a report attachment card
  (`📄 <report>` + `Preview`/`Open`); Markdown is never rendered inside the
  conversation. The Markdown Preview moved to the right column
  (Explorer → Preview → Properties), and Board conversation bubbles now render
  plain chat text.
- `RuntimeWriter.prepareReportFile`: the report file is resolved up front so the
  attachment card renders immediately; the background auto-save writes to it.
- `preview` i18n key added to en_US and zh_TW.

---

## [v0.1.0] - 2026-07-30

### Added

- Initial AOOS release
- Flutter Linux desktop application
- Workspace Framework: page lifecycle, commands, keyboard handling
- Runtime Engine: object model, repository, manager, selection service
