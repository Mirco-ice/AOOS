# PR39 Report: Conversation-first Workbench

## Summary

PR39 re-frames the Workbench around conversations. The left sidebar is now a **Conversation List** grouped by Department (straight from the existing Runtime folders — no new Conversation model, no new workflow system), and the center is a browser-style tab bar where each tab is an independent conversation that keeps its own state.

Three tab kinds exist:

- **Board** (pinned, not closable) — the existing Board Workspace.
- **Conversation** — a `WorkspacePanel` pinned to one Department, opened by tapping a report in the sidebar or via the `+` button.
- **Document** — a read-only Markdown document, opened by double-clicking any Markdown file in the Runtime Explorer.

Tabs stay alive via `IndexedStack`: switch away and back and the conversation history, streaming state, and department are preserved. Nothing in the Runtime, WorkflowService, Agent, data models, or Theme was modified.

## Modified Files

| File | Change |
| --- | --- |
| `lib/shared/layout/workspace_layout.dart` | Rewritten: left = `ConversationListPanel`, center = `WorkspaceTabBar` + `IndexedStack` of tab contents; `_openTab`/`_openBoard`/`_openConversation`/`_openDocument`/`_addConversationTab`/`_closeTab`; old `_GovernancePanel` tree removed |
| `lib/shared/widgets/conversation_list_panel.dart` | **NEW** — left sidebar: Board + Departments grouped from Runtime, each listing its `Reports/*.md` (and Board `01_Governance/02_Board/*.md`) |
| `lib/shared/widgets/workspace_tabs.dart` | **NEW** — `WorkspaceTabKind {board, conversation, document}`, `WorkspaceTabInfo`, `WorkspaceTabBar` (with `+`), read-only `DocumentTab` |
| `lib/shared/widgets/workspace_panel.dart` | New optional `department` pin: pinned Conversation tabs ignore global selection and show a static department label |
| `lib/shared/widgets/runtime_explorer.dart` | New `onOpenInTab`; single-click still previews, double-click opens a Markdown file in a new center tab; ListTiles wrapped in `Material` |
| `lib/shared/services/runtime_folder_service.dart` | Added `@visibleForTesting setRootForTest(String path)` so tests can open a fixture without the native picker |
| `assets/i18n/en_US.json`, `zh_TW.json` | `conversations`, `conversation`, `new_conversation`, `no_conversations`, `close_tab`, `open_in_new_tab` |

## Behavior

- **Conversation List** groups Board and Departments with light glyphs (`🏛`/`🏗`/`📦`/`📈`/`🎨`/`📁`). A conversation is just an existing Markdown report; tapping it opens/activates that Department's conversation tab. Empty departments show `no_conversations`.
- **Tabs** are deduplicated by id (`conversation:$department`, `document:${path}`, `board`). The `+` button opens a new conversation tab for the currently selected department. Tabs stay alive (IndexedStack), so switching preserves each conversation's history.
- **Document tabs** render Markdown read-only in the center; they are independent of the right-panel preview (single-click preview vs double-click open).

## Verification

- `flutter analyze` — clean except the 2 pre-existing info lints in `runtime_service.dart:32` and `workspace_session.dart:6`, left untouched.
- `flutter test test/conversation_flow_test.dart` — end-to-end widget test against a real temp Runtime fixture: sidebar groups appear; tapping PR38 opens a pinned Product conversation; a mock run produces `# Report`; the `+` button opens `New Conversation`; README previews on the right; switching back to PR38 shows the pinned department and the preserved report. **Passed.**
- `flutter test test/widget_test.dart` — app launch smoke test now uses a desktop-size surface (AOOS is a desktop app; the 800×600 default surface overflows the pre-existing `BoardWorkspace`). **Passed.**
- `flutter build linux --release` — builds successfully.

## Known Limitations

- The conversation list is read-only today (no new-conversation composer, no renaming); it mirrors reports that already exist in Runtime.
- `setRootForTest` is test-only; the real flow still uses the native folder picker.

## Commit

`5461509` PR39: Conversation-first Workbench

Task complete — stopping here per constitution.
