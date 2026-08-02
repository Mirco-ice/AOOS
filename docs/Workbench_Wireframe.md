# Workbench Wireframe

Product Department · Critical UX Reset · AOOS is a **Conversation Workspace**, not a
Markdown Viewer / Report Viewer / Document Reader.

**ONE rule:** the center panel ALWAYS shows a conversation. Never replace the
center panel with generated documents.

---

## 1. Target wireframe — center panel

```
+-------------------------------------------------------------------------------+
|  Tabs:  [🏛 Board]  [📦 Product]  [🏗 Architecture]  [Review]   [+]          |
+-------------------------------------------------------------------------------+
|                                                                               |
|   🤖 Assistant                                                                |
|   I'm reviewing the Runtime...                                                |
|                                                                               |
|   👤 User                                                                     |
|   Review Architecture.                                                        |
|                                                                               |
|   🤖 Assistant                                                                |
|   Analysis completed.                                                         |
|                                                                               |
|   📄 Architecture_Report.md                                                   |
|   Status: Saved                                                               |
|   [ Preview ]   [ Open ]   [ Copy Path ]                                      |
|                                                                               |
|   🤖 Assistant                                                                |
|   Waiting for your next instruction.                                          |
|                                                                               |
|                                                                               |
+-------------------------------------------------------------------------------+
|  Prompt:  ______________________________________________________  [▶ Execute] |
+-------------------------------------------------------------------------------+
```

### 1.1 Element annotations

| # | Element | Behaviour |
|---|---------|-----------|
| A | Tab bar | `Board` is pinned. Each department is its own conversation tab (`Product`, `Architecture`, …). `+` opens a new conversation tab. |
| B | Assistant bubble | Left-aligned, shows a `🤖 Assistant` sender label. Text is the AI's streaming/response message. |
| C | User bubble | Right-aligned, shows a `👤 User` sender label. Text is the dispatched instruction. |
| D | Streaming | Streams INSIDE the latest assistant bubble; the bubble grows until the run completes. |
| E | Report card | Attachment of the assistant message. Shows `📄 <name>.md`, `Status: Saved`, and exactly three buttons: `Preview`, `Open`, `Copy Path`. Nothing more. |
| F | Follow-up bubble | After a completed run, the assistant emits `Waiting for your next instruction.` |
| G | Composer | Single-line prompt input with `▶ Execute` on the right (chat style). |

### 1.2 Composer — running state (necessary affordance, flagged)

While a run is active the `▶ Execute` control becomes `■ Stop` in the same slot,
so the single-row composer keeps its shape. The approval must confirm this
single exception to the wireframe's idle state.

---

## 2. Conversation rules (binding)

- Every interaction is a chat bubble.
- Every user message is a bubble.
- Every AI response is a bubble.
- Streaming stays inside the latest assistant bubble.
- Generated reports appear ONLY as attachment cards.
- Never render the report inline.
- The conversation NEVER changes when a document is previewed or opened.

## 3. Report card (exact)

```
📄 Report.md
Status: Saved
[Preview] [Open] [Copy Path]
```

Nothing more.

- **Preview** → the right-hand Preview panel (conversation untouched).
- **Open** → a new independent Document tab (conversation tab stays open).
- **Copy Path** → copies the report's absolute path to the clipboard.
- **Status** → `Saved` only after the Runtime write confirmed; shows an error
  state when the save failed (never a false "Saved").

## 4. Preview & documents

- **Single click** (explorer / card) → Preview in the RIGHT panel.
- **Double click** → Open Document Tab.
- Document tabs are independent; conversation tabs remain open.
- Opening a document NEVER replaces a conversation tab.

## 5. Runtime

- Runtime remains storage.
- Explorer stays on the right. Properties stay on the right.
- Neither is the primary workspace.

## 6. Forbidden

- Do NOT display an entire Markdown document inside the conversation.
- Do NOT replace chat bubbles with Markdown.
- Do NOT replace the conversation with task details.
- Do NOT replace the conversation with generated reports.

## 7. Visual reference

The center panel should feel like **ChatGPT / Claude / Cursor Chat**,
NOT **Obsidian / a Markdown editor**.

Visual language for the wireframe:
- User bubbles right, assistant bubbles left.
- Rounded bubbles, no raw Markdown text anywhere in the conversation.
- No mission card, no department/model selector bar inside the conversation
  (the department IS the tab; the model is a technical detail).
- Single-line composer, not a tall textarea.
