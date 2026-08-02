# Current UI vs Wireframe — Mismatch List

Target: `docs/Workbench_Wireframe.md`.
Basis of comparison: current center panel = `WorkspacePanel`
(`lib/shared/widgets/workspace_panel.dart`), tabs = `WorkspaceTabBar`
(`lib/shared/widgets/workspace_tabs.dart`), layout = `WorkspaceLayout`
(`lib/shared/layout/workspace_layout.dart`).

---

## Mismatches (must change)

### M1 — Mission card sits inside the conversation
- **Current:** `_buildMissionCard` (`workspace_panel.dart:362-461`) renders the
  Current Mission (id, title, department, status, description, accept / run
  prompts) at the TOP of every conversation panel, above the chat.
- **Wireframe:** the conversation starts directly with the assistant bubble.
- **Violation:** "Do NOT replace the conversation with task details."
- **Fix:** remove the mission card from the conversation panel. Mission
  governance belongs to the Board tab, not the department chat.

### M2 — Department + Model selector bar sits inside the conversation
- **Current:** `_buildSelectorBar` (`workspace_panel.dart:288-354`) renders a
  Department dropdown + Model dropdown row at the top of the panel.
- **Wireframe:** no selector bar; the department IS the tab
  (`Board | Product | Architecture`); the model is a technical detail.
- **Fix:** drop the selector bar from the conversation. The pinned department
  comes from the tab. Model selection moves out of the primary chat (kept for
  the agent workflow, but not as in-conversation furniture).

### M3 — Conversation tab titled by report id, not by department
- **Current:** `_openConversation(department, title)` (`workspace_layout.dart:89-96`)
  titles the tab with the report/conversation id (e.g. `PR38`).
- **Wireframe:** tabs are departments (`Product`, `Architecture`).
- **Fix:** title department conversation tabs by the department name. Document
  tabs keep the filename.

### M4 — No sender labels on bubbles
- **Current:** `_MessageBubble` (`workspace_panel.dart:666-723`) renders
  anonymous colored bubbles (user right / assistant left); no `🤖 Assistant` /
  `👤 User` labels.
- **Wireframe:** every bubble carries a sender label.
- **Fix:** add sender labels to bubbles.

### M5 — No "Waiting for your next instruction." follow-up
- **Current:** after completion the conversation ends at the report card; the
  input area shows a small "Done" row (`workspace_panel.dart:559-584`).
- **Wireframe:** the assistant emits `Waiting for your next instruction.` as the
  newest bubble after a completed run.
- **Fix:** emit a localized follow-up assistant bubble when a run completes;
  remove the "Done" text row.

### M6 — Report card missing Status and Copy Path
- **Current:** `_ReportAttachment` (`workspace_panel.dart:727-787`) shows
  `📄 <name>` + `Preview` + `Open` only.
- **Wireframe:** card shows `Status: Saved` and a third `Copy Path` button.
- **Fix:** add a status line (only `Saved` after the Runtime write confirms —
  also closes QA CB-1, no false "Saved") and a `Copy Path` action (clipboard).

### M7 — Composer is a tall textarea with a separate button row
- **Current:** `_buildInputArea` (`workspace_panel.dart:519-607`) is a 4–8 line
  `TextField` with `Execute` and `Stop` side-by-side BELOW the field.
- **Wireframe:** a single-line prompt with `▶ Execute` on the right.
- **Fix:** single-row chat composer; `▶ Execute` swaps to `■ Stop` while running
  (the flagged affordance in §1.2 of the wireframe).

### M8 — Agent completion can still render raw Markdown in a bubble
- **Current:** `_MessageBubble` falls back to
  `SelectableText(text: <markdown>)` when a completion has no attached report
  (`workspace_panel.dart:700-705`). Today every completed run attaches a card,
  so the raw body is never shown — but the path exists.
- **Wireframe:** reports appear ONLY as attachment cards; raw Markdown never
  renders in the conversation.
- **Fix:** harden — an agent completion with no report renders a neutral
  "Completed" bubble, never the raw Markdown body.

---

## Already compliant (no change needed)

| Rule | Where |
|------|-------|
| Reports appear only as attachment cards (not inline) | `_finishRun` attaches `reportFile`; bubble renders the card (`workspace_panel.dart:173-186, 694-699`) |
| Streaming stays inside a bubble | awaiting bubble streams text (`workspace_panel.dart:485-486`) |
| Preview belongs to the right panel (single-click / card Preview) | `_previewReport` → `MarkdownPreviewService` (`workspace_panel.dart:508-511`) |
| Double-click opens an independent Document tab | `_openDocument` adds a new tab, conversation preserved (`workspace_layout.dart:99-106`) |
| Opening documents never replaces conversation tabs | tabs use `_openTab` with distinct ids (`workspace_layout.dart:67-77`) |
| Explorer / Preview / Properties on the right | `workspace_layout.dart:262-276` |
| Left sidebar = Conversation List grouped by department | `ConversationListPanel` |
| First-launch empty state is a chat prompt | `workspace_panel.dart:473-484` |

---

## Summary

| Mismatch | ID | Size |
|----------|----|------|
| Mission card inside conversation | M1 | remove block |
| Department/Model selector bar inside conversation | M2 | remove block |
| Conversation tab titled by report id | M3 | rename tab title |
| No sender labels on bubbles | M4 | add labels |
| No "Waiting for your next instruction." | M5 | add follow-up bubble |
| Card lacks Status / Copy Path | M6 | extend card |
| Tall textarea composer | M7 | single-line composer |
| Latent raw-Markdown bubble path | M8 | harden fallback |
