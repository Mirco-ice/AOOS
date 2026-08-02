# AOOS Workbench v1.0 RC1

*Based on `docs/QA_Report_v1.0.md` (QA01, commit `a849855`).*

> **Update (UX reconstruction, commits `87c8650`…`4441273`):** CB-1 is
> **resolved** (UX03 surfaces the save outcome on the report card — `Saved` /
> `Saving…` / `Save Failed`, never a false "Saved") and FB-3 is **resolved** (the
> department/model selector bar no longer exists; the model selector moved to
> the app bar). See `docs/UX_Implementation_Report.md`.

---

## Overall Status

**Ready:**
- End-to-end chairman flow: dispatch task → stream → Markdown report
  attachment card → auto-save to Runtime → sidebar Recent update.
- Conversation tabs (create / close / switch, state preserved), titled by
  department.
- Conversation-only center panel per the approved wireframe; single-line
  composer with `▶ Execute` ↔ `■ Stop`; sender labels and follow-up bubble;
  report card Status + Copy Path.
- Model selector in the app bar; real local Agent auto-selected on launch.
- Cancel mid-stream (no card, no file), rapid double-Execute guard.
- Ctrl+Enter / Ctrl+N / Ctrl+R shortcuts (when a field is focused).
- Invalid-Runtime detection with a clear error panel (no crash).
- Release binary launches cleanly on Linux (1280x720 window; only a harmless
  Atk-CRITICAL accessibility warning).

**Not Ready:**
- Small-window overflow — the Board still clips 128 px at heights ≤ 600 px
  (FB-2; the old selector 40 px clip is gone).
- "Markdown Preview" shows raw source instead of rendered Markdown (UX-1).

---

## Blocking Issues

Issues that must be fixed before release.

### FB-2 — Board workspace overflow at heights ≤ 600 px (Major)
- **Severity:** Major
- **Estimated difficulty:** S
- **Estimated implementation time:** 0.5 day
- **Risk:** Low. Enforce a minimum window height (or scroll fallback) so the
  Board `Column` (`board_workspace.dart:283`) never clips.

### UX-1 — Markdown Preview does not render Markdown (Major)
- **Severity:** Major
- **Estimated difficulty:** S
- **Estimated implementation time:** 0.5 day
- **Risk:** Low. Reuse `MarkdownView` in the Preview panel
  (`runtime_preview_panel.dart`) so tables, checklists and code render as in the
  Document tab.

---

## Non-blocking Issues

UX and quality improvements that can wait until v1.1.

| ID | Item | Category |
|----|------|----------|
| FB-1 | Empty prompt should not dispatch a "(empty task)" run | AI Workflow |
| UX-2 | No first-run onboarding / Runtime explanation | Startup |
| UX-3 | Validation errors use developer jargon (START_HERE.md, 00_Core) | Startup |
| UX-4 | Demo mock agent indistinguishable from a real model in the UI | AI Workflow |
| UX-5 | Stopping a run leaves no cancelled/errored marker | AI Workflow |
| UX-6 | "New Conversation" blocks Execute until a Department is picked | Conversation |
| UX-7 | Global shortcuts require an existing focus target | Keyboard |
| PP-1 | RuntimeLoader scans/reads synchronously on the UI thread | Performance |
| PS-* | Polish suggestions from QA01 (help menu, min-window polish, ATK warning) | Polish |

---

## Release Recommendation

### 🟡 Release Candidate

The core promise works end to end and the agent-workflow safety behaviors all
pass. Remaining gate to 🟢 Release:

- **FB-2** visibly clips the Board the moment a user shrinks the window — a
  quality defect in a desktop app.
- **UX-1** undermines reviewing reports: a panel titled "Markdown Preview" that
  shows raw source is misleading.

Neither is architectural or hard. Resolve both and re-test, then release.

---

## Proposed Minimum Patch Release: v1.0 RC2

Only the critical fixes. Everything else moves to v1.1.

**In scope for v1.0 RC2:**
- FB-2 — Board workspace small-window overflow (minimum height / scroll)
- UX-1 — Markdown Preview renders Markdown (reuse `MarkdownView`)

*(CB-1 and FB-3 were resolved by the UX reconstruction commits `87c8650`…
`4441273`.)*

**Deferred to v1.1:**
- FB-1 (empty-prompt guard), UX-2…UX-7, PP-1, and all polish suggestions.

**Acceptance gate for RC2:** re-run the QA probe suite
(`test/qa_workbench_test.dart`) plus the existing tests, verify the Board no
longer overflows at 900x600 / 640x480, and confirm the Preview panel renders a
table/checklist/code sample.
