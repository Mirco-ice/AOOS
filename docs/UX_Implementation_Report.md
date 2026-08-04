# UX Implementation Report — Conversation Workspace Reconstruction

> Task: make the Workbench actually usable end-to-end. Stop iterating on the
> old design; rebuild the center panel as a true Conversation Workspace per the
> approved wireframe (`docs/Workbench_Wireframe.md`), and make real AI execution
> work out of the box.
>
> Branch `pr39-conversation-first` (HEAD `4441273`).

## Result

The center panel is now a pure conversation workspace:

- **No mission card, no department/model selector bar** inside the conversation
  (M1, M2). The center is chat only.
- **Chat bubbles** with sender labels `🤖 Assistant` / `👤 User` (M4), and a
  neutral `Waiting for your next instruction.` follow-up after every completed
  run (M5).
- **Report card** = `📄 <name>.md` · `Status: Saved/Saving…/Save Failed` ·
  `[Preview] [Open] [Copy Path]` (M6). Status reflects the real `RuntimeWriter`
  outcome — never a false "Saved".
- **Single-line composer**; `▶ Execute` swaps to `■ Stop` in the same slot while
  running, never both (M7, D1). Enter and Ctrl+Enter both dispatch.
- **Agent completion without a report** renders a neutral "Completed" bubble —
  never the raw Markdown body (M8).
- **Conversation tabs titled by department** (M3); the `+` button (and Ctrl+N)
  follows the currently selected sidebar department, never asks again (D3).
- **Model selector lives in the top app bar**, shown only when a provider is
  reachable, backed by a new `ModelService` (D2). A model is auto-selected on
  launch so the **real local Agent runs by default**; when Ollama is down,
  Execute falls back to the demo Mock Agent.

## Commits

| Commit | Scope |
|--------|-------|
| `87c8650` | UX01 — conversation-only center; single-line composer (Execute↔Stop); M8 hardening; model auto-select |
| `be73466` | UX02 — sender labels + follow-up bubble |
| `91513e3` | UX03 — report card Status + Copy Path (closes QA CB-1) |
| `ad4d5b0` | UX04 — department-named conversation tabs (M3, D3) |
| `4441273` | UX05 — ModelService + app-bar model selector (D2) |
| *(this)*  | UX06 — i18n parity check, docs, final verification |

Scope held: only Workbench presentation files changed. No Runtime, Agent,
Workflow, data-model, storage or Explorer-behaviour changes.

## Verification

- `flutter analyze` — clean (2 pre-existing `info` notes unrelated to this task).
- `flutter test` — **13/13 green**.
- `flutter build linux --release` — builds; the binary launches and stays alive
  (smoke-tested on X11; only the pre-existing harmless Atk-CRITICAL warning).
- QA-Window overflow probe: was **2** overflows at small sizes, now **1**
  (the removed selector bar's 40 px overflow is gone; the remaining 128 px
  overflow is in pre-existing Board/right-panel layout, tracked in
  `docs/Release_Readiness.md` as FB-2).

## Notes for reviewers

- **Status assertion timing**: the card Status depends on a real async file
  write. In widget tests the mock run is executed inside `tester.runAsync` so
  the write's future continuation actually completes (fake-async timers never
  deliver it); this is a test-environment detail, not a production path.
- `docs/Current_vs_Wireframe.md` M1–M8 mismatches are all resolved.
- Non-blocking leftovers (v1.1 backlog): UX-1 Preview renders raw Markdown
  (right panel), startup guidance for first-time users, Board/right-panel
  overflow at tiny window sizes.
