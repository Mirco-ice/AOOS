# Workbench v1.0 Implementation Roadmap

Document ID: SPEC-001-ROADMAP-01

Status: Proposal — requires Product approval per SPEC-001 §21

Base: PR39 (commit `5461509`)

Gap reference: `docs/PR39_vs_SPEC001.md`

---

# 1. Principles for every PR

- **One PR = one working day** (SPEC-001 §21, repo constitution: Small Task / Small Commit).
- Each PR is **independently reviewable**: merges cleanly alone, keeps the app runnable, adds one coherent capability.
- **No new Workflow, no new Runtime Model, no new platform abstraction** without a separate Proposal.
- Every PR ends with a Markdown report in `docs/`.
- Save-to-Runtime work stays in the **Agent adapter** (the Agent saves its own report); the Workbench only refreshes and displays.

---

# 2. Roadmap

| PR | Title | Gaps closed | Focus |
| --- | --- | --- | --- |
| **PR40** | Save report to Runtime + Explorer refresh | G1, G2 | Close the 30-second loop |
| **PR41** | Conversation panel completion | G4, G10 | Model selector + Cancel |
| **PR42** | Sidebar & layout polish | G6, G7 | Expandable groups, 25/50/25 |
| **PR43** | Right panel completion | G5 | Properties region |
| **PR44** | AI output rendering | G3 | Markdown render (pending decision) |
| **PR45** | Performance verification | G9 | Measure §18 targets |
| (PR41-a) | Tab identity decision | G8 | Small decision/refactor, may fold into PR40 |

Each is described below with: goal, scope, files, acceptance, and risks. Only PR40 is required to reach the v1.0 Definition of Done loop.

---

# 3. PR40 — Save report to Runtime + Explorer refresh (Critical)

**Goal:** after Execute completes, the generated Markdown report is written into the Runtime and the Explorer shows it. Closes the last two steps of the 30-second loop and the v1.0 DoD.

**Scope:**

- In the Agent adapter layer (mock today), after producing the report Markdown, **save it** to `04_Workspace/Departments/<dept>/Reports/<ID>.md`.
  - The ID must be unique (timestamped), not the hardcoded `PR-20260801-000000` in `mock_agent_adapter.dart:39`.
  - Handle the "file already exists" case (append suffix or regenerate).
- The mock reports its saved path through the existing `onCompleted` contract — **no new interface** (extend the completion payload with the path, or keep the report text and derive the path).
- After save, `RuntimeFolderService` re-lists the Reports folder so the Explorer (and Conversation List) shows the new file. This is a **refresh notification**, not a new index.
- Mission linkage (optional in this PR): mark the department's current Mission as Review with the report path via the existing `MissionService.markReview(id, path)` — only if a Mission exists for the department.

**Files (expected):** `mock_agent_adapter.dart`, `runtime_folder_service.dart` (add a refresh), `workspace_panel.dart` (status text after save), i18n keys (e.g. "report saved"), `docs/PR40-Report.md`.

**Acceptance:**

1. Execute a task in a Product conversation.
2. Report appears in the conversation AND a new `<ID>.md` exists in `04_Workspace/Departments/Product/Reports/`.
3. Explorer's Folders view and the left Conversation List show the new report (after refresh).
4. Conversation history, tabs, and pinning are unchanged.

**Risks:** Runtime write is new territory → keep it inside the Agent adapter so the Workbench never owns data. ID collisions → timestamped generator. Refresh churn → notify once per save.

---

# 4. PR41 — Conversation panel completion (Model + Cancel)

**Goal:** bring the Department conversation prompt up to spec §9: Model selector and Cancel.

**Scope:**

- Add a **model selector** to the conversation panel's prompt area, populated from `OllamaAdapter.fetchModels()` (reuse the Board's empty-state pattern `board_workspace.dart:306-327`). Graceful when no server: hint "no local models", Execute disabled or mock fallback.
- Rename/align the **Stop** action to spec's **Cancel** behavior (functionally identical today; decide whether to relabel in i18n).
- Keep the current mock execution; do **not** wire the real Ollama adapter yet unless separately approved (that is a bigger change).

**Files:** `workspace_panel.dart`, i18n keys, `docs/PR41-Report.md`.

**Acceptance:** prompt area shows Prompt + Model + Execute + Cancel + status; Execute runs and streams; no server → graceful hint; conversation state preserved.

**Note:** if the Product decision (G8) changes tab identity, PR41 rides on the same panel and can absorb the small refactor.

---

# 5. PR42 — Sidebar & layout polish (Expandable groups, 25/50/25)

**Goal:** match spec §4 and §5: collapsible department groups and the 25/50/25 default ratio.

**Scope:**

- Make each department group in `ConversationListPanel` **collapsible** (expand/collapse indicator; default expanded). Board group stays pinned-visible. Empty departments show the group header only.
- Change default panel fractions in `workspace_layout.dart` from 0.20/0.20 to **0.25/0.25** (still user-resizable).

**Files:** `conversation_list_panel.dart`, `workspace_layout.dart`, `docs/PR42-Report.md`.

**Acceptance:** groups collapse/expand with state preserved; default launch ratio is 25/50/25; no behavior change to tabs or conversations.

**Risk:** collapsing a group hides its conversations — the spec explicitly asks for it, so low risk. Keep a "collapse all" affordance only if trivial.

---

# 6. PR43 — Right panel completion (Properties)

**Goal:** implement the third right-panel region from spec §12.

**Scope:**

- Add a **Properties** region below the Preview: for the currently selected Markdown file show its metadata (ObjectType, ID, Department, Related, etc.) parsed from the `---` front matter (reuse `RuntimeMetadataService`), plus path and size.
- Pure presentation; reads existing data. No dialogs, no refresh.

**Files:** `runtime_explorer.dart` (or a small new widget), i18n keys, `docs/PR43-Report.md`.

**Acceptance:** selecting a file shows its metadata read-only; no file selected → empty state; layout stays three-column.

---

# 7. PR44 — AI output rendering (Markdown render)

**Goal:** spec §11 — render AI output as Markdown (headings, code blocks, tables, checklists) with live streaming.

**Scope:**

- **Decision first:** confirm v1 needs rendered Markdown vs raw selectable text. If rendered: evaluate a lightweight renderer (e.g. `flutter_markdown`) with code/table/checklist support, streaming buffer that re-renders per chunk, and safe handling of arbitrary Agent output.
- Replace raw `SelectableText` in `_MessageBubble`/`ConversationBubble` with the renderer; keep selectability if possible.

**Files:** new widget or `conversation_bubble.dart`, `pubspec.yaml`, `docs/PR44-Report.md`.

**Acceptance:** report headings/emphasis/code/tables render; streaming updates without losing scroll position; long reports stay fast.

**Risk:** new dependency + rendering surface. Mitigate: feature-flag or A/B with raw text; keep raw text as fallback.

---

# 8. PR45 — Performance verification (§18)

**Goal:** verify or adjust the performance targets.

**Scope:**

- Measure Conversation switch, Tab switch, preview, explorer refresh, and frame rate in the desktop app (simple timing logs or `PerformanceOverlay`).
- Fix any target that fails (likely only LLM first-token, which depends on Ollama).

**Files:** measurement harness or diagnostics only; `docs/PR45-Report.md`.

**Acceptance:** documented measurements for each §18 metric; any regression fixed.

---

# 9. Priority & Recommendation

- **Must do before v1.0:** PR40 (closes the loop) — this is the only PR strictly required by §20 DoD.
- **Recommended next:** PR41 and PR42 (small, safe, high visible polish).
- **Decide early:** G8 tab identity (fold into PR40/41) and G3 Markdown rendering (gate PR44).
- **Defer:** PR43 and PR45 unless acceptance feedback demands them.

---

*Roadmap is planning output only. No production code was written or modified. Each PR above is a Proposal requiring Product Department approval per SPEC-001 §21.*
