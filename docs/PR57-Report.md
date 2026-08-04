---
ObjectType: Report
ID: PR57
Department: Product
Status: Completed
---

# PR57 Report: Model Scope Unification

## 1. Root Cause(s)

AOOS rendered two model selectors with identical semantics:

- The **app-title-bar selector** (`CustomAppBar`) and the **Board
  Conversation selector** (`BoardWorkspace`) both displayed the bare model
  name (e.g. `qwen3.6:27b`) as the DropdownButton label, with no scope text.

GUI automation (semantics dumps, coordinate scripts, widget tests) could not
distinguish the two controls: both exposed the same label (`qwen3.6:27b`), so a
script could target the wrong selector. New users also could not tell which
model would be affected by changing which dropdown.

There was no shared scope vocabulary. The Global selector is a **Default
Model** (the model used for newly created conversations), and the conversation
selector is a **Conversation Model** (only the current conversation). Neither
was named as such.

## 2. Modified Files

- `lib/shared/widgets/custom_app_bar.dart` — Global selector now carries a
  visible **"Default Model"** label, a `Tooltip`, a unique
  `Key('global_model_selector')`, and a scoped `Semantics(label: ...)`
  container. The DropdownButton still binds `ModelService.selectedModel`.
- `lib/shared/widgets/board_workspace.dart` — the Board Conversation selector
  now carries a visible **"Conversation Model"** label, a `Tooltip`, a unique
  `Key('conversation_model_selector')`, and a scoped `Semantics(label: ...)`
  container. It still keeps its own local `_selectedModel`, fully independent
  of the Global model.
- `lib/shared/services/model_service.dart` — added test-only
  `setModelsForTest(List<String>, {selected})` so widget tests can drive the
  selectors without a live Ollama server.
- `assets/i18n/en_US.json`, `assets/i18n/zh_TW.json` — added
  `default_model` ("Default Model" / "預設模型") and
  `conversation_model` ("Conversation Model" / "對話模型").
- `test/model_scope_test.dart` — new: verifies exactly one Global selector,
  exactly one Conversation selector, unique scope labels, and that changing
  the Global model never changes the Conversation selector.

## 3. Validation Result

- `flutter analyze`: **No issues found**.
- `flutter test`: **47/47 passed** (was 45; +2 new PR57 tests).
- Live UI verification (debug build, DISPLAY=:0, semantics dump):
  - Global selector: `tooltip: "預設模型"`, label
    `"預設模型\n預設模型\nqwen3.6:27b"`.
  - Conversation selector: label
    `"對話模型\n對話模型\nqwen3.6:27b"`.
  - No bare unqualified `qwen3.6:27b` label appears in the tree; the model
    name is always scoped.
  - Changed the Global model to `gpt-oss:20b` → Global selector now shows
    `"預設模型\n預設模型\ngpt-oss:20b"`, while the Conversation selector stayed
    at `qwen3.6:27b` — proving the two selectors never affect each other.
  - The Board Conversation dropdown opened its model list
    (`qwen3.6:27b`, `gpt-oss:20b`, `qwen3.5:35b-a3b`, ...) and a selection was
    applied while leaving the Global selector untouched.

Acceptance mapping:

| Criterion | Result |
| --- | --- |
| `flutter analyze` passes | ✓ No issues found |
| `flutter test` passes | ✓ 47/47 |
| Scope labels are unique | ✓ `Default Model` vs `Conversation Model` |
| No duplicated ambiguous model selectors | ✓ two scoped selectors, no bare duplicates |
| Existing conversations remain compatible | ✓ selectors keep their own state, no model logic changed |
| GUI automation no longer confuses model selectors | ✓ unique `Key`s + scoped semantics |

## 4. UI Before / After

**Before** — both selectors exposed only the model name:

```
Top app bar:        qwen3.6:27b            (no scope)
Board Conversation: qwen3.6:27b            (no scope)
```

**After** — every selector declares its scope:

```
Top app bar:        Default Model  [qwen3.6:27b ▾]     (tooltip + semantics: Default Model)
Board Conversation: Conversation Model  [qwen3.6:27b ▾] (tooltip + semantics: Conversation Model)
```

The visible scope label sits next to each dropdown, the Tooltip repeats it on
hover, and the semantics container exposes a unique label per selector so
automation can target `global_model_selector` vs `conversation_model_selector`.

## 5. Remaining Known Issues

- The Department-level model selector ("Architecture Model", "Product Model")
  does not exist yet; it is reserved per the PR scope. When added it must use
  the same scoped-label convention.
- `WorkbenchDataPanel` still contains an unused hard-coded model list
  (`gpt-4o` / `claude-3-5-sonnet` / `deepseek-v3`) but is never mounted by the
  layout, so it is not reachable from the UI.
- The Conversation selector starts unselected until the user picks a model; it
  does not automatically inherit the Global Default Model. This preserves the
  existing "select a model first" flow and the two selectors stay independent.
