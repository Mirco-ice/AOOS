# PR49 — Conversation-First UX Correction

---
ObjectType: Report
ID: PR49
Department: Product
Status: Completed
Commit: (head of pr39-conversation-first)
---

## Objective

Apply the critical UX correction: the Workspace must always remain a
conversation, never a document viewer. AOOS is an AI Workbench (ChatGPT +
Cursor + VSCode feel), not Obsidian / a Markdown editor / a file explorer / a
document reader. The center panel layout is fixed and never changes —
`Tabs / Conversation / Prompt / Model / Execute / Cancel / Status`. Runtime
remains storage; Markdown lives in the Runtime and is shown only in the Right
Preview panel or a dedicated Document tab.

No new features. No Runtime redesign. Pure interaction-model refactor reusing
existing widgets.

## What was done

| Feature | Where |
| --- | --- |
| Agent completions become a chat bubble with a report attachment card (`📄 <report>` + `Preview` / `Open`); the Markdown body is never rendered inside the conversation | `workspace_panel.dart` |
| Streaming run stays a plain chat bubble (no Markdown rendering mid-stream) | `workspace_panel.dart` |
| Inline Markdown preview removed from the center panel (center is conversation-only) | `workspace_panel.dart` |
| Markdown Preview moved to the right column: `Runtime Explorer → Preview → Properties` | `runtime_preview_panel.dart` (new), `workspace_layout.dart` |
| `Preview` opens the report in the right-hand panel; `Open` opens a dedicated Document tab | `workspace_panel.dart`, `workspace_layout.dart` |
| Board conversation bubbles render plain chat text (no `MarkdownView`) | `conversation_bubble.dart` |
| Report file resolved synchronously on completion so the attachment renders immediately; background auto-save writes to that exact file | `runtime_writer.dart` (`prepareReportFile` + `target`), `workspace_panel.dart` |
| `preview` i18n key (en_US + zh_TW) | `assets/i18n/*.json` |

## Design note

The report's target file is computed up front via `RuntimeWriter.prepareReportFile`
when the run completes, so the agent bubble presents the attachment card the
moment the run finishes instead of after the (async) write. The save then
writes to that same path. This also removes the transient raw-markdown flash
in the conversation.

## Files modified (PR49)

- `lib/shared/widgets/workspace_panel.dart` — attachment-card bubbles, plain
  streaming text, removed inline center preview, `onOpenDocument` callback
- `lib/shared/widgets/runtime_preview_panel.dart` (new) — right-hand Markdown
  Preview panel
- `lib/shared/layout/workspace_layout.dart` — passes `onOpenDocument`, adds the
  Preview panel to the right column
- `lib/shared/services/runtime_writer.dart` — `prepareReportFile` + `target`
  write path
- `lib/shared/widgets/conversation_bubble.dart` — plain chat text bubbles
- `assets/i18n/en_US.json`, `zh_TW.json` — `preview` key
- `test/conversation_flow_test.dart` — asserts the attachment-card UX
- `CHANGELOG.md`, `Progress.md`

## Verification

- `flutter analyze` — clean (2 pre-existing off-limits infos only)
- `flutter test` — both tests pass; the conversation flow test now asserts the
  completed run becomes a report attachment card (`Preview` / `Open`) and is
  auto-saved back to the Runtime Reports folder
- `flutter build linux --release` — succeeds
