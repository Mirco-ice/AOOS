# PR39 vs SPEC-001: Gap Analysis

Document ID: SPEC-001-GAP-01

Status: Draft (Product planning only — no implementation)

Base: PR39 (commit `5461509` / report fix `dd19ba0`)

Reference: `SPEC-001_AOOS_Workbench_v1.0.md` (Product Draft, stored in the demo Runtime under `04_Workspace/Departments/Product/00_Planning/`)

---

# 1. Classification Legend

- ✅ **Implemented** — behavior exists in PR39 and matches the spec.
- 🟡 **Partial** — exists but deviates from or only covers part of the spec.
- ❌ **Missing** — not implemented; required for v1.0.
- ⛔ **Out of scope (v1)** — explicitly deferred by SPEC-001 §19, or pre-existing architecture.

---

# 2. Section-by-Section Analysis

## §1 Vision — ✅ Implemented (conceptually)

The three-layered model (Conversation = work, Runtime = data, Workbench = desk) is the existing architecture. PR39 made the Conversation List the primary navigation, and Runtime stays read-only. Nothing to build; this is the product compass.

## §2 Product Goal — 🟡 Partial

Goal: *dispatch in 30 seconds*: Department → Conversation → Assign Task → AI Working → Markdown Report → Runtime Saved.

Current state:

| Step | Status | Notes |
| --- | --- | --- |
| Department | ✅ | Conversation List groups by department; selecting a department |
| Conversation | ✅ | Tapping a report opens/activates a pinned Conversation tab |
| Assign Task | 🟡 | Prompt → Execute works, but there is no per-conversation **model selector** and no Mission linkage from a Conversation |
| AI Working | ✅ | Mock streams `Working…` progress lines |
| Markdown Report | ✅ | Mock generates a Markdown report displayed in the conversation |
| **Runtime Saved** | ❌ | **Reports are never written to the Runtime.** The mock builds the markdown but discards it |

**Gap:** the last step of the 30-second loop (Save Runtime → Explorer update) does not exist yet. Until a conversation run writes a report into `04_Workspace/Departments/<dept>/Reports/`, the product loop is not closed.

## §3 Core Principles

### Principle 1: Conversation First — ✅ Implemented
PR39 replaced the old governance sidebar with a Conversation List; tapping a conversation is now the primary action. Right-panel Explorer remains a browser, not the home screen.

### Principle 2: Runtime is Storage — ✅ Implemented
All Runtime access is read-only browsing. No operation is routed through the Explorer.

### Principle 3: Never interrupt current work — 🟡 Partial
Tabs (IndexedStack) keep conversation state alive, and double-click opens a document **without** switching away from the active conversation tab. This matches the intent.

**Risk:** the pin model is *per department, one tab per department*. Opening the same department from two reports reuses the same tab, so "Review" and "PR39" for Product would share one conversation. That is a deliberate simplification, but if the spec's "Conversation 不互相覆蓋" (tabs don't overwrite each other) means *one tab per conversation/report*, the dedup rule needs a Proposal.

### Principle 4: Everything around Conversation — 🟡 Partial
Tabs, streaming, and preview are conversation-centric. The Board tab is a separate product surface (pre-existing, unchanged) and is conversation-shaped already. Document tabs are read-only viewers — they support work without interrupting the conversation, which the spec allows.

## §4 Layout — 🟡 Partial

Spec: three columns at **25% / 50% / 25%**.

Current: left and right panels default to **20% each** (`_defaultFraction = 0.20` in `workspace_layout.dart:30`), center flexible. User-resizable via dividers.

**Gap:** default ratio differs from spec. Minor change: set defaults to 0.25/0.25 (proposal-worthy, UI-only).

## §5 Left Sidebar — 🟡 Partial

Spec wants:

- 🏛 Board group with its documents (BOD-001…)
- 📦 Product with PR37/PR38/PR39…
- 🏗 Architecture, 📈 Market, 🎨 Design groups
- **Each Department expandable**
- Conversations directly clickable

Current:

| Spec | Status | Notes |
| --- | --- | --- |
| Board group + docs | ✅ | `01_Governance/02_Board/*.md` listed under a 🏛 Board group |
| Department groups | ✅ | One group per department with glyph, listing `Reports/*.md` |
| Departments expandable | ❌ | Groups are **always expanded**; no collapse toggle |
| Conversations clickable | ✅ | Tap opens/activates the conversation tab |

**Gap:** the "每個 Department 可展開" (each department can expand/collapse) behavior is missing. PR39 renders every group expanded with a scroll; there is no collapsed state and no indicator. This is a UX affordance, not a data model change.

## §6 Conversation — ✅ Implemented

Tapping a conversation immediately activates its tab (or opens a new one). No full-page refresh, no Runtime re-read, history is preserved because tabs live in an `IndexedStack` (`workspace_layout.dart:203`). Matches the spec.

## §7 Workspace — ✅ Implemented

The center panel contains: browser tabs, conversation history, prompt, AI output, status (Working/Done). All present.

## §8 Browser Tabs — 🟡 Partial

Spec: `PR37 │ PR38 │ Review │ +`, with add / switch / close / drag (future).

Current:

| Spec | Status | Notes |
| --- | --- | --- |
| Add (`+`) | ✅ | `WorkspaceTabBar` add button opens a new conversation tab |
| Switch | ✅ | Click to activate |
| Close | ✅ | Per-tab close icon; Board tab pinned |
| Drag (future) | ⛔ | Explicitly "未來" in the spec — defer |
| Tabs don't overwrite each other | 🟡 | Dedup is *per department*, so two reports of one department share a tab (see §3 P3 risk) |

**Gap:** decide the tab identity model. Spec examples show a tab per report title (PR37, PR38, Review). Current model is one tab per department. Needs a Product decision before the next PR.

## §9 Prompt Area — 🟡 Partial

Spec: Prompt + Execute + **Model** + **Cancel** + Working Status, fixed at bottom.

Current (`workspace_panel.dart` `_buildInputArea`):

| Spec | Status | Notes |
| --- | --- | --- |
| Prompt | ✅ | Multi-line TextField |
| Execute | ✅ | Execute button |
| Model | ❌ | No model selector in the conversation panel (the Board workspace has one; the Department panel does not) |
| Cancel | 🟡 | A **Stop** button exists and discards the pending completion (`_handleStop`) |
| Working Status | ✅ | Streaming text + Done indicator |

**Gap:** Model selector and a Cancel/Stop with working status are partially there. Naming is `Stop` vs spec's `Cancel` — functionally equivalent. Add the model selector (reuse `OllamaAdapter.fetchModels`).

## §10 Execute — ✅ Implemented

Working… → Streaming… → Done, with a non-blocking `await` (`_runMock`). The mock's `_handleExecute` is non-blocking; Stop discards stale completions via `_mockRun`. UI stays responsive.

**Note:** the real `OllamaAdapter` already streams tokens; the Department panel is currently wired to the **mock**, not the real adapter.

## §11 AI Output — 🟡 Partial

Spec: Markdown, code block, table, checklist, streaming output; images future.

Current: every agent message is a `SelectableText` of the raw Markdown (`_MessageBubble` in `workspace_panel.dart`, `ConversationBubble` for Board). Streaming works for the mock (progress lines) and Ollama (real tokens).

| Spec | Status | Notes |
| --- | --- | --- |
| Markdown | 🟡 | Raw text, not rendered — no headings/bold/tables visual styling |
| Code block | ❌ | No syntax highlighting / block rendering (raw text only) |
| Table | ❌ | No table rendering |
| Checklist | ❌ | No checkbox rendering |
| Streaming | ✅ | Mock and Ollama stream; text updates per token |
| Image (future) | ⛔ | Deferred |

**Gap:** Markdown *rendering* is the largest UX gap in this section. Whether v1 needs real Markdown rendering or raw text is acceptable is a Product decision.

## §12 Runtime (right panel) — 🟡 Partial

Spec: Explorer + Preview + **Properties** — three regions.

Current: Explorer (browse) + Preview (collapsible Markdown preview). **Properties does not exist.**

**Gap:** a Properties region (object metadata, ID, type, relations) is missing. Purely presentational; reads from existing Runtime metadata.

## §13 Explorer — ✅ Implemented

The right panel only browses the Runtime (Objects and Folders views). Not a workspace. Matches.

## §14 Preview — ✅ Implemented

Single-click previews; double-click opens a tab. No dialogs. Matches PR39 behavior in the Runtime Explorer (`runtime_explorer.dart`).

## §15 Open Markdown — ✅ Implemented

Double-click README.md → browser tab → readable, without interrupting the conversation. Matches.

## §16 Workflow — 🟡 Partial

Full loop: Department → Conversation → Prompt → Execute → AI Working → Streaming → Markdown → **Save Runtime** → **Explorer Update** → Continue Conversation.

| Step | Status | Notes |
| --- | --- | --- |
| Department → Conversation → Prompt → Execute | ✅ | |
| AI Working → Streaming | ✅ | |
| Markdown | ✅ | Displayed in conversation |
| **Save Runtime** | ❌ | Report is not written to `<dept>/Reports/` |
| **Explorer Update** | ❌ | No auto-refresh after a save (no save exists) |
| Continue Conversation | ✅ | |

**Gap:** the "Save Runtime → Explorer Update" segment is missing entirely. This is the single most important missing piece for the v1.0 loop (see §2).

## §17 UX Rules — ✅ Implemented

| Forbidden | Status |
| --- | --- |
| Dialogs | ✅ No dialogs in the work flow (native picker only) |
| Full-page refresh | ✅ None |
| Page-switch to chat | ✅ Tabs + pinned conversations |
| Lose current context | ✅ IndexedStack preserves state |
| Rebuild all widgets | ✅ Only the active tab rebuilds on switch |
| Explorer as home screen | ✅ Explorer is a browser |

## §18 Performance — 🟡 Partial (mostly satisfied, unmeasured)

| Metric | Status | Notes |
| --- | --- | --- |
| Conversation switch <100ms | ✅ | IndexedStack keeps tabs alive; instant |
| Tab switch <50ms | ✅ | IndexedStack; instant |
| Markdown preview <150ms | ✅ | Reads a file on demand |
| Explorer refresh <100ms | ✅ | In-memory index + folder listing |
| LLM first token <2s | ⛔ | Depends on Ollama/server; not measured; no streaming indicator tuning |
| Streaming continuous | ✅ | Ollama streams |
| 60 FPS | 🟡 | No profiling done; unverified |

**Risk:** performance targets are untested. A profiling/verification pass is a proposal candidate, not an implementation.

## §19 Future Features — ✅ Correctly deferred

Search, Graph, Plugin, Memory, Multi-Agent, Dashboard, Theme, Voice, Workflow Engine are all absent and **should stay absent** in v1. PR37 removed Search from scope; nothing re-adds it.

## §20 Definition of Done — ❌ Not met

The end-to-end DoD requires: open app → yesterday's PR38 → continue chat → assign work → AI works → Markdown generated live → **auto-saved to Runtime** → **Explorer shows the new file** → next conversation.

The only missing block is the persistence half (auto-save + Explorer update). Everything before it is demonstrable today.

## §21 Engineering Rules — ✅ Honored

PR39 followed the rules: no new Workflow, no UX redesign without approval, no new Runtime model, no new platform abstraction. The gap analysis and roadmap below are Proposals for Product approval, per this section.

## §22 Product Acceptance — ✅ Guiding principle

Acceptance = natural, smooth, daily-worthy. The roadmap below prioritizes the loop-closing features over feature count.

---

# 3. Gap Summary

| ID | Gap | Spec section | Severity |
| --- | --- | --- | --- |
| G1 | **Save generated report to Runtime** (`<dept>/Reports/`) | §2, §16, §20 | Critical — closes the product loop |
| G2 | **Explorer auto-update after save** | §16, §20 | Critical — part of DoD |
| G3 | Markdown **rendering** (headings, code, table, checklist) | §11 | High UX |
| G4 | **Model selector** in the conversation prompt area | §9 | Medium |
| G5 | **Properties** region in the right panel | §12 | Medium |
| G6 | Expandable **department groups** in the sidebar | §5 | Medium UX |
| G7 | Default panel ratio 25/50/25 | §4 | Low |
| G8 | Tab identity model (per-department vs per-conversation) | §3 P3, §8 | Decision needed |
| G9 | Performance measurement pass | §18 | Low/risk |
| G10 | Cancel naming vs Stop | §9 | Trivial |

---

# 4. UX Differences (PR39 vs Spec)

1. **Pinned department tab:** PR39 shows a static department label in the conversation panel; the spec implies a per-conversation identity (tab titled by report). Visually similar, semantically different.
2. **Always-expanded sidebar:** spec wants collapsible groups; PR39 shows all groups flat.
3. **Raw Markdown output:** spec implies rendered Markdown; PR39 shows selectable plain text (intentional PR38/39 choice).
4. **20/60/20 panels:** spec says 25/50/25.
5. **Stop vs Cancel:** naming only.
6. **No Properties panel:** spec lists three right-panel regions.

---

# 5. Technical Risks

| Risk | Impact | Mitigation |
| --- | --- | --- |
| **Report ID collisions** when saving (`PR-20260801-000000` is hardcoded in the mock) | Save fails / overwrite | Timestamped, unique ID generator + "already exists" handling (small, safe) |
| **Persistence touches Runtime** — a Runtime writer is new territory | Violates "Runtime is Storage, Agent executes" if done wrong | Keep the write in the Agent adapter layer (Agent saves its own report), not in the Workbench; Workbench only refreshes |
| **Markdown rendering** adds a dependency (e.g. `flutter_markdown`) | New package, new surface, possible security surface | Evaluate whether v1 needs rendered Markdown at all; plain text may be acceptable |
| **Explorer auto-refresh** could cause rebuild churn | Performance (§18) | Refresh only on save notification; keep in-memory index, re-list Reports folder |
| **Model selector** couples Department panel to Ollama fetch | Fails gracefully when no server | Reuse the existing `fetchModels()` empty-state pattern from BoardWorkspace |
| Tab identity decision (G8) touches navigation core | Re-work of `_openTab` dedup | Decide before PR40; cheap to change now, costly later |

---

# 6. Suggested Implementation Order

The ordering is **dependency-first**: close the loop, then polish, then extend.

1. **G1 + G2 (Save + Explorer update)** — closes the 30-second loop; the highest product value. Enables the full DoD demo.
2. **G8 (tab identity decision)** — must be decided before reworking tabs; cheap now, costly later.
3. **G4 (model selector)** — natural next step for the conversation panel; reuses existing code.
4. **G6 (expandable sidebar groups)** — pure UX polish, isolated to the sidebar.
5. **G7 (panel ratio 25/50/25)** — trivial; can ride along with any PR.
6. **G5 (Properties panel)** — right-panel completion.
7. **G3 (Markdown rendering)** — biggest UX surface; evaluate need before investing.
8. **G9 (performance pass)** — verify targets after the loop is closed.

---

*This document is planning output only. No production code was written or modified. Implementation requires Product approval per SPEC-001 §21.*
