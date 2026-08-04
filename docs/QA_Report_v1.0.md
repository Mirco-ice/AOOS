# AOOS Workbench v1.0 RC1 — QA Report

- **Product under test:** AOOS Workbench v1.0 RC1
- **Binary:** `build/linux/x64/release/bundle/aoos_workbench`
- **Tester role:** QA Engineer, acting as a first-time AOOS user
- **Date:** 2026-08-02
- **Environment:** Linux (X11, DISPLAY=:0), Flutter 3.44.4 stable
- **Observation method:** scripted UI probes driving the real widget tree
  (`test/qa_workbench_test.dart`, 11 probes), live-window launch check, and
  source inspection. Nothing was fixed — this report documents what was found.

---

## Executive Summary

**Score: 7 / 10**

The core promise works: open a Runtime, pick a conversation, dispatch a task,
watch it stream, get a Markdown report attachment card, and have the report
auto-saved back to Runtime. Tabs, cancel, keyboard shortcuts, invalid-Runtime
handling and rapid-execute guarding all behaved correctly.

**Major blockers:**
1. **Silent save failure (CB-1).** When a report cannot be written to Runtime,
   the UI still shows a report attachment card with Preview / Open / Done — the
   chairman believes work was saved when it was not. This breaks the product's
   core "Runtime is the only source of truth" promise.
2. **Layout overflows on smaller windows (FB-2, FB-3).** The window is
   resizable, but the Board workspace clips 128 px of content at heights
   ≤ 600 px and the Department/Model selector clips 40 px at narrow widths.

**Minor issues:** empty prompt still dispatches a task; the "Markdown Preview"
panel shows raw Markdown source instead of rendered Markdown; no first-run
onboarding; mock agent is indistinguishable from a real one in the status UI.

**Suggestions:** surface save errors with retry; render Markdown in the Preview
panel (reuse `MarkdownView`); add a minimum window size; add first-run guidance
and an onboarding hint pointing to the "Open Runtime" button.

---

## Critical Bugs

### CB-1 — Silent save failure: UI claims a report was saved, Runtime never receives it
- **Category:** Runtime / AI Workflow
- **Severity:** Critical
- **Steps:**
  1. Open a Runtime whose `Reports` folder is unwritable (read-only, permission
     error, disk full, missing parent).
  2. Execute a task in a pinned department conversation and wait for completion.
- **Expected:** The UI must tell the user the report could not be saved, or
  retry, so Runtime (the single source of truth) is never silently out of date.
- **Actual:**
  - The conversation shows the full report attachment card (Preview / Open) and
    a "Done" indicator, exactly as if the save succeeded.
  - No file is written to `04_Workspace/Departments/<dept>/Reports/` (verified:
    0 files on disk while the card is shown).
  - Clicking **Open** on that card opens a Document tab that reads a file that
    does not exist → shows "(empty document)".
  - The failure is only a `debugPrint` in
    `lib/shared/services/runtime_writer.dart:70-75` and never reaches the UI.
- **Root cause:** `_finishRun` adds the attachment card unconditionally
  (`lib/shared/widgets/workspace_panel.dart:173-186`); the save is then fired
  "best effort" and its result is discarded (`workspace_panel.dart:191-202`,
  `runtime_writer.dart:70-75`).
- **Evidence:** `test/qa_workbench_test.dart` → `QA-Runtime: save failure is
  silent, card still claims report` (probe passes, proving the card appears and
  the file is absent).

---

## Functional Bugs

### FB-1 — Execute with an empty prompt dispatches a real task
- **Category:** AI Workflow
- **Severity:** Minor
- **Steps:** Open a conversation, leave the input empty, press Execute.
- **Expected:** Execute is disabled for blank input, or the user is asked for a
  task.
- **Actual:** A task labelled "(empty task)" is dispatched and the agent runs
  (streams "Working…"). With a real Ollama model this would prompt the model
  with "(empty task)". Accidental clicks launch meaningless work.
- **Root cause:** no blank check in
  `lib/shared/widgets/workspace_panel.dart:204-238`.
- **Evidence:** `QA-AI: empty prompt still dispatches a task` probe.

### FB-2 — Board workspace clips 128 px of content at window heights ≤ 600 px
- **Category:** Window
- **Severity:** Major
- **Steps:** Resize the window to 900x600 (or 640x480) with the Board tab active.
- **Expected:** The layout adapts; all Board content remains reachable.
- **Actual:** `A RenderFlex overflowed by 128 pixels on the bottom` — the Board
  `Column` at `lib/shared/widgets/board_workspace.dart:283` cannot fit; content
  is clipped and unreachable. Occurs at both 900x600 and 640x480.
- **Evidence:** `QA-Window` probe (captured overflow errors).

### FB-3 — Department/Model selector clips 40 px at narrow widths
- **Category:** Window
- **Severity:** Major
- **Steps:** Resize the window to 900x600 or 640x480 with a conversation open.
- **Expected:** Department and Model selectors remain fully visible.
- **Actual:** `A RenderFlex overflowed by 40 pixels on the right` — the selector
  `Row` at `lib/shared/widgets/workspace_panel.dart:293` overflows; the Model
  dropdown is partially clipped.
- **Evidence:** `QA-Window` probe (captured overflow errors).

---

## UX Problems

### UX-1 — "Markdown Preview" shows raw Markdown source, not rendered Markdown
- **Category:** Preview
- **Severity:** Major
- **Steps:** Open a report/README in the Runtime Explorer (single-click).
- **Expected:** A rendered preview (tables as tables, `- [x]` as checkboxes,
  code fenced, headings styled) — like the Document tab already does via
  `MarkdownView`.
- **Actual:** The panel renders the **raw source**: `| Fruit | Price |` rows,
  `- [x] done item`, ```print(1)``` with backticks. The panel is literally titled
  "Markdown Preview" (`runtime_preview_panel.dart:77`) but never renders
  Markdown (`runtime_preview_panel.dart:47-51` uses `SelectableText(content)`).
  The same document looks completely different in Preview vs the Document tab.
- **Evidence:** `QA-Preview` probe — content is present as raw text and never
  rendered to ☑/☐.

### UX-2 — No first-run onboarding; the empty state explains nothing
- **Category:** Startup / UX
- **Severity:** Minor
- **Steps:** Launch for the first time with no Runtime.
- **Expected:** A first-time user understands what to do within seconds.
- **Actual:** The user sees the Board workspace, an empty Conversations sidebar,
  and a right panel with a folder-off icon, "No Runtime Selected" and an
  "Open Runtime" button. Nothing explains what a "Runtime" is, where to get one,
  or what to do first. There is no hint or tooltip anywhere on first launch.
- **Evidence:** `QA-Startup: first launch without a Runtime` probe (no guidance
  text found); empty state at `runtime_explorer.dart:406-431`.

### UX-3 — Invalid-Runtime error is developer jargon
- **Category:** Startup
- **Severity:** Minor
- **Steps:** Open a folder that is not a valid Runtime.
- **Expected:** "This doesn't look like an AOOS Runtime — choose the folder
  containing START_HERE.md and 00_Core, 01_Governance, 02_Objects, 04_Workspace."
- **Actual:** "Missing START_HERE.md (boot entry point)." /
  "Missing required folder: 00_Core" (`runtime_loader_service.dart:130-137`) —
  file/folder names a first-time user has never heard of.
- **Evidence:** `QA-Startup: Ctrl+R on an invalid Runtime` probe.

### UX-4 — Demo agent is indistinguishable from a real agent in the status UI
- **Category:** AI Workflow
- **Severity:** Minor
- **Steps:** Run with Ollama unavailable or misconfigured (here it returned HTTP
  400 → "No local models").
- **Expected:** The UI should state the output came from the built-in demo
  agent, or warn that no real model is connected.
- **Actual:** Execute still runs the built-in mock agent and the status shows
  only "Done". The fact that it was a demo run is only discoverable by reading
  the report body ("produced by the AOOS Mock Agent"). A first-time user cannot
  tell the difference from the UI.
- **Root cause:** `workspace_panel.dart:229-237` only tracks mock-vs-real for
  the "Done · <model>" suffix; no explicit indicator when the mock is used.

### UX-5 — Stopping a run leaves no trace of what happened
- **Category:** AI Workflow
- **Severity:** Minor
- **Steps:** Execute, then press Stop mid-stream.
- **Expected:** A clear "cancelled" state, or the stream progress is kept for
  context.
- **Actual:** The streaming text disappears and the conversation shows only the
  user message. Nothing indicates the run was cancelled vs completed vs failed.
- **Root cause:** `workspace_panel.dart:241-249` clears state with no marker.

### UX-6 — "New Conversation" tab silently blocks Execute until a Department is picked
- **Category:** Conversation
- **Severity:** Minor
- **Steps:** Ctrl+N / "+" to open a New Conversation, type a task, press Execute.
- **Expected:** The department requirement is obvious before execution.
- **Actual:** A snackbar "Please select a Department." appears
  (`workspace_panel.dart:206-216`) only after pressing Execute; the dropdown is
  small and easy to miss.

### UX-7 — Keyboard shortcuts need an existing focus target
- **Category:** Keyboard
- **Severity:** Minor
- **Steps:** Launch, press Ctrl+N or Ctrl+R without clicking anything first.
- **Expected:** Global shortcuts work immediately.
- **Actual:** Shortcuts only fire once some field holds focus (verified in
  probes: Ctrl+R/Ctrl+N do nothing until a TextField is focused). On first
  launch nothing is focused, so the shortcuts appear dead until the user clicks
  into an input.
- **Evidence:** probes had to focus a field before shortcuts worked; minimal
  Shortcuts/Actions experiment confirms the focus requirement.

---

## Performance Problems

### PP-1 — Runtime loading blocks the UI thread
- **Category:** Runtime / Startup
- **Severity:** Minor (scales linearly)
- **Steps:** Open or refresh (Ctrl+R) a large Runtime.
- **Actual:** `RuntimeLoaderService.load` scans folders and reads every Markdown
  file **synchronously** on the UI thread (`listSync(recursive)` +
  `readAsStringSync`, `runtime_loader_service.dart:151-179`). Measured: 1200
  files ≈ 39–42 ms. For tens of thousands of files this becomes a visible
  freeze during open/refresh.
- **Evidence:** `QA-Perf` probe (1200 files = 39 ms, index = 1200 entries).

---

## Missing Features

- **MF-1:** Blank-input validation — Execute should be disabled (or require a
  task) instead of dispatching "(empty task)".
- **MF-2:** Save-failure feedback — the conversation should surface a
  failed auto-save and offer a retry instead of silently dropping the report.
- **MF-3:** Responsive/minimum-window handling — no minimum window size or
  scroll fallback prevents the small-window overflows.
- **MF-4:** First-run onboarding — no guided first step ("Open a Runtime to get
  started"), no hint about where to find a Runtime.
- **MF-5:** Real-agent indicator — no UI signal that output came from the demo
  mock rather than a real model.
- **MF-6:** Global keyboard shortcuts with no focus requirement.

---

## Polish Suggestions

- **PS-1:** Render Markdown in the Preview panel by reusing `MarkdownView`
  (same as the Document tab) so tables, checklists and code blocks are readable.
- **PS-2:** Make the first-run empty state instructive: "Open a Runtime" as the
  primary action with a one-line explanation of what a Runtime is.
- **PS-3:** Focus the input field on startup so Ctrl+R / Ctrl+N work
  immediately.
- **PS-4:** Show a small help menu/tooltip listing the shortcuts
  (Ctrl+Enter, Ctrl+N, Ctrl+R).
- **PS-5:** Humanize the validation errors (e.g., list the required folders in
  plain language).
- **PS-6:** Add a cancelled/errored state to stopped runs instead of clearing
  the stream silently.
- **PS-7:** Resolve the Linux startup warning `Atk-CRITICAL **:
  atk_socket_embed: assertion 'plug_id != NULL' failed` (accessibility bridge);
  the app launches and shows its 1280x720 "AOOS" window regardless.
- **PS-8:** Enforce a sensible minimum window size and/or make the center
  selector bar wrap to avoid the 40 px horizontal overflow.

---

## Release Recommendation

**🟡 Release Candidate**

The end-to-end chairman flow (dispatch → stream → Markdown report → auto-save)
works, and all five agent-workflow safety behaviors tested correctly
(streaming, cancel, rapid-execute guard, tab persistence, invalid-Runtime
handling). Nothing crashed during the session.

However, two issues should be resolved before a ✅ Ready release:

1. **CB-1 (silent save failure)** — presenting a saved report that was never
   persisted contradicts the core product promise. At minimum the UI must show
   a save error; ideally it offers retry. Fix is small and contained to
   `_finishRun`/`_autoSave`.
2. **FB-2 / FB-3 (small-window layout overflows)** — a desktop app that clips
   content when the user resizes the window is a visible quality defect; a
   minimum window size or responsive layout is needed.

The raw-Markdown preview (UX-1) is strongly recommended for the same release
since reviewing reports is the chairman's primary action, and the silent mock
agent (UX-4) should be flagged so users aren't misled.

---

## Appendix — Good behaviors verified (probes passed)

- First launch renders cleanly; no crash with or without a Runtime.
- Ctrl+R on an invalid folder shows the validation error panel (no crash).
- Conversation tabs: create (+ / Ctrl+N), close, switch — state is preserved.
- Execute → stream → report attachment card → auto-save → sidebar Recent update
  (reports appear in the folder on disk).
- Rapid double-Execute is guarded (second tap ignored).
- Cancel mid-stream: no card, no file, no Done indicator.
- Ctrl+Enter dispatches from the input; Ctrl+N opens a new tab (when focused).
- Table / code / CJK / emoji content is preserved in the Preview panel (as raw
  text — see UX-1).
