# AOOS Workbench v0.8 — Architecture Reference

> **Last Updated:** 2026-07-31  
> **Version:** v0.8 (Workspace Framework)

---

## Table of Contents

1. [Overall Architecture](#overall-architecture)
2. [Layer Responsibilities](#layer-responsibilities)
3. [Data Flow](#data-flow)
4. [Event Flow](#event-flow)
5. [Dependency Rules](#dependency-rules)
6. [Repository Pattern](#repository-pattern)
7. [State Management](#state-management)
8. [Workspace Architecture](#workspace-architecture)
9. [Runtime Engine Architecture](#runtime-engine-architecture)
10. [Future Markdown Runtime Integration](#future-markdown-runtime-integration)
11. [Engineering Rules](#engineering-rules)

---

## Overall Architecture

AOOS Workbench follows a **layered architecture** with strict one-way dependencies:

```
┌─────────────────────────────────────────┐
│  Presentation Layer (UI Pages)          │
│  Features: Dashboard, Board, Task...    │
├─────────────────────────────────────────┤
│  Workspace Framework Layer              │
│  Layout · Commands · Keyboard · Context │
├─────────────────────────────────────────┤
│  Service Layer                          │
│  RuntimeService (Provider facade)       │
├─────────────────────────────────────────┤
│  Manager Layer                          │
│  RuntimeManager (CRUD orchestration)    │
│  RuntimeSelectionService                │
├─────────────────────────────────────────┤
│  Repository Layer                       │
│  RuntimeRepository (data store)         │
├─────────────────────────────────────────┤
│  Data Layer                             │
│  RuntimeObject, Enums, Mock data       │
└─────────────────────────────────────────┘
```

Each layer depends only on the layer directly below it. No upward or cross-layer dependencies are allowed.

---

## Layer Responsibilities

### UI Layer (`features/`)

- **Responsibility:** Render feature-specific views and handle user interactions
- **What it does:** Display data, capture user input, trigger commands
- **What it does NOT do:** Contain business logic, manage data persistence, implement filtering/sorting algorithms
- **Allowed imports:** `shared/framework/*`, `shared/widgets/*`, `runtime/runtime.dart` (via Provider)

### Workspace Framework Layer (`shared/framework/`)

- **Responsibility:** Provide common workspace infrastructure for all pages
- **Components:**
  - `PageControllerMixin` — lifecycle hooks for page states
  - `WorkspaceContext` — shared workspace state (selection, filters, sort)
  - `CommandManager` — command registry and execution
  - `WorkspaceKeyboardHandler` — keyboard shortcut dispatch

### Service Layer (`runtime/runtime_service.dart`)

- **Responsibility:** Expose a unified ChangeNotifier API for Provider consumption
- **What it does:** Delegate to RuntimeManager and RuntimeSelectionService, wire up listeners
- **What it does NOT do:** Implement CRUD logic directly, query the repository

### Manager Layer (`runtime/runtime_manager.dart`, `runtime/runtime_selection_service.dart`)

- **Responsibility:** Orchestrate business operations
- **RuntimeManager:** CRUD operations, lifecycle management, error handling
- **RuntimeSelectionService:** Selection state, filtering, sorting

### Repository Layer (`runtime/runtime_repository.dart`)

- **Responsibility:** Data storage and retrieval
- **What it does:** In-memory object storage, CRUD at data level, mock data seeding
- **What it does NOT do:** Handle UI concerns, manage ChangeNotifier listeners

### Data Layer (`runtime/runtime_object.dart`)

- **Responsibility:** Define data contracts
- **Includes:** `RuntimeObject` model, `RuntimeObjectType` enum, `RuntimeObjectStatus` enum

---

## Data Flow

Data flows **down** from the repository to the UI. Commands and user actions flow **up** from the UI to the repository.

```
User Action (click, keyboard)
    ↓
UI Page (Feature widget)
    ↓
CommandManager.execute()  or  RuntimeService.method()
    ↓
RuntimeManager / RuntimeSelectionService
    ↓
RuntimeRepository (data mutation)
    ↓
ChangeNotifier.notifyListeners()
    ↓
Provider broadcasts to all listening widgets
    ↓
UI rebuilds with new data
```

### Data Flow Example: Object Selection

```
User clicks an object card
    →  UI calls RuntimeService.selectObject(obj)
    →  delegates to RuntimeSelectionService.selectObject(obj)
    →  selection state updated, notifyListeners()
    →  Provider broadcasts
    →  InspectorPanel rebuilds showing object details
    →  StatusBar rebuilds showing selection count
```

### Data Flow Example: Command Execution

```
User presses Ctrl+R
    →  WorkspaceKeyboardHandler intercepts
    →  maps to CommandIds.refresh
    →  CommandManager.execute('refresh')
    →  dispatches to current page via GlobalKey
    →  PageControllerMixin.onRefresh() called
    →  page rebuilds or reloads data
```

---

## Event Flow

Events flow through two parallel channels:

### Channel 1: Provider-based reactive updates

```
RuntimeRepository change
    → RuntimeManager.notifyListeners()
    → RuntimeService._onManagerChanged()
    → RuntimeService.notifyListeners()
    → Provider broadcasts to context.watch<RuntimeService>() consumers
    → UI rebuilds
```

### Channel 2: Command-based imperative actions

```
User gesture (keyboard / toolbar click)
    → WorkspaceKeyboardHandler  or  Toolbar button onPressed
    → CommandManager.execute(commandId)
    → WorkspaceCommand.onExecute() callback
    → dispatches to PageControllerMixin via GlobalKey
    → Page handles the command
```

---

## Dependency Rules

### Allowed Dependencies (one-way, top-to-bottom)

```
features/     ──→  shared/framework/
shared/framework/ ──→  runtime/runtime.dart (types only, via Provider)
runtime/runtime_service.dart  ──→  runtime/runtime_manager.dart
runtime/runtime_service.dart  ──→  runtime/runtime_selection_service.dart
runtime/runtime_manager.dart  ──→  runtime/runtime_repository.dart
runtime/runtime_selection_service.dart  ──→  runtime/runtime_manager.dart
runtime/runtime_repository.dart  ──→  runtime/runtime_object.dart
```

### Forbidden Dependencies

- `features/` must NOT import from other feature folders
- `runtime/` must NOT depend on any UI framework classes (except ChangeNotifier)
- `shared/framework/` must NOT contain business logic
- `shared/widgets/` must NOT implement data operations
- Repository must NOT depend on UI
- No circular dependencies between layers

---

## Repository Pattern

The `RuntimeRepository` implements the **Repository Pattern**:

### Characteristics

1. **Abstraction over data source:** Currently an in-memory `List<RuntimeObject>`, but can be replaced with file-based, database-backed, or network-backed storage without changing consumer code
2. **Collection-like interface:** Provides `add()`, `remove()`, `findById()`, `findByType()`, `search()`, etc.
3. **No business logic:** Only data access operations. Filtering and sorting live in `RuntimeSelectionService`. CRUD orchestration with error handling lives in `RuntimeManager`.
4. **Deterministic mock data:** `generateMockObjects()` produces consistent test data for development

### Repository API

| Method | Purpose |
|---|---|
| `getAll()` | Return all objects (unmodifiable list) |
| `findById(id)` | Find by unique identifier |
| `findByType(type)` | Filter by RuntimeObjectType |
| `findByStatus(status)` | Filter by RuntimeObjectStatus |
| `search(query)` | Case-insensitive search on id and title |
| `add(object)` | Insert new object (throws if duplicate) |
| `remove(id)` | Delete by id |
| `updateStatus(id, status)` | Change object status |
| `updateTitle(id, title)` | Rename object |
| `duplicate(id)` | Clone an object with new id |
| `clear()` | Remove all objects |
| `count` | Total object count |
| `countByType()` | Objects grouped by type |
| `seedMockData()` | Populate with development fixtures |

---

## State Management

### Approach: Provider (ChangeNotifier pattern)

AOOS Workbench uses the **Provider** package with the ChangeNotifier pattern for state management.

### State objects

| State Object | Type | Scope | Contents |
|---|---|---|---|
| `RuntimeService` | `ChangeNotifierProvider` | App-level (in `app.dart`) | All runtime data, selection, filters |
| `WorkspaceContext` | Available for Provider | Workspace-level | Current page, selected object, search text, filters, sort |
| `CommandManager` | Local (in WorkspaceLayout) | Workspace shell | Registered commands |

### RuntimeService

The primary state object. Created once in `app.dart`, available app-wide via `context.watch<RuntimeService>()` or `context.read<RuntimeService>()`.

It is a **thin facade** that:
- Delegates CRUD to `RuntimeManager`
- Delegates selection/filter/sort to `RuntimeSelectionService`
- Wires up listeners from both underlying services
- Exposes a unified API for UI consumers

### WorkspaceContext

Holds workspace-level shared state:
- Current active page identifier
- Selected RuntimeObject reference
- Search query text
- Status filter
- Type filter
- Sort option

Can be used by multiple pages to share filter state or by the Inspector panel to know which object is selected.

---

## Workspace Architecture

### Layout Structure

Every page uses the same workspace layout:

```
┌──────────────────────────────────────────────────┐
│  CustomAppBar (title, actions)                    │
├────────┬─────────────────────────┬───────────────┤
│        │                         │               │
│ Navig- │  Feature Page           │  Inspector    │
│ ation  │  (provided by current   │  Panel        │
│ Rail   │   route)                │               │
│        │                         │               │
│        │  ┌───────────────────┐  │               │
│        │  │ Status Bar        │  │               │
│        │  └───────────────────┘  │               │
└────────┴─────────────────────────┴───────────────┘
```

### Page Lifecycle

Pages implement `PageControllerMixin` to get lifecycle hooks:

| Hook | When Called | Purpose |
|---|---|---|
| `onOpen()` | Page becomes active | Initialize page state, load data |
| `onRefresh()` | User triggers refresh (Ctrl+R) | Reload data, reset filters |
| `onClose()` | Page is navigated away | Clean up resources, save state |

### Command System

Commands are registered centrally in `WorkspaceLayout.initState()`:

```
CommandManager
    ├─ refresh  (Ctrl+R)
    ├─ search   (Ctrl+F)
    ├─ new      (Ctrl+N)
    ├─ delete   (Delete)
    ├─ edit     (future shortcut)
    └─ escape   (Esc)
```

Commands are dispatched to the current page via `GlobalKey<State>` lookup. The page's `PageControllerMixin` handles the command or returns false to indicate it was not handled.

### Keyboard Shortcuts

Defined in `WorkspaceKeyboardShortcuts.entries`:

| Shortcut | Command | Description |
|---|---|---|
| Ctrl+F | search | Focus search |
| Ctrl+R | refresh | Refresh current page |
| Ctrl+N | new | Create new object |
| Delete | delete | Delete selected object |
| Esc | escape | Clear selection |

Shortcuts are processed by `WorkspaceKeyboardHandler` which wraps the entire Scaffold and uses Flutter's `Shortcuts` + `Actions` system.

---

## Runtime Engine Architecture

The Runtime Engine manages the complete lifecycle of `RuntimeObject` instances.

### Components

```
RuntimeService              (Provider facade)
    ├── RuntimeManager             (CRUD orchestration)
    │       └── RuntimeRepository  (data store)
    └── RuntimeSelectionService    (selection, filter, sort)
            └── RuntimeManager     (reads data via manager)
```

### RuntimeObject Model

```dart
class RuntimeObject {
  String id;                   // Unique identifier
  RuntimeObjectType type;      // board, department, agent, project, task, etc.
  String title;                // Human-readable name
  RuntimeObjectStatus status;  // active, inactive, pending, completed
  DateTime createdAt;          // Creation timestamp
  DateTime updatedAt;          // Last modification timestamp
  Map<String, dynamic> metadata; // Flexible extension data
}
```

### RuntimeObjectType Values

`board`, `department`, `agent`, `project`, `task`, `knowledge`, `observation`, `decision`, `document`

### RuntimeObjectStatus Values

`active`, `inactive`, `pending`, `completed`

---

## Future Markdown Runtime Integration

### Current State

Runtime data is seeded via `RuntimeRepository.generateMockObjects()` which creates hardcoded `RuntimeObject` instances in Dart.

Markdown files exist in `runtime_data/` but are not yet loaded or parsed at runtime.

### Planned Integration

```
runtime_data/
    boards/main_control_board.md
    boards/simulation_board.md
    departments/operations_department.md
    projects/aoos_platform_v2.md
    ...
        ↓  (Markdown parser)
    RuntimeObject instances
        ↓  (inject into repository)
    RuntimeRepository.add()
        ↓
    Same UI, same data flow
```

### Integration Points

1. **Parser:** New module reads `.md` files from `runtime_data/`, extracts YAML front-matter and content, maps to `RuntimeObject` fields
2. **Loader:** Replaces `seedMockData()` call with file-based loading in `RuntimeManager.load()`
3. **Schema:** Markdown front-matter defines id, type, title, status, metadata
4. **Backward compatibility:** Falls back to mock data if `runtime_data/` is empty or unreadable

### What Will NOT Change

- UI layer remains unchanged
- Workspace framework remains unchanged
- Command system remains unchanged
- Provider structure remains unchanged
- RuntimeService API remains unchanged

---

## Engineering Rules

### Layer Purity

1. **UI must not contain business logic.** Feature pages render data and capture input only. All filtering, sorting, and CRUD operations belong in the runtime layer.
2. **Repository must not depend on UI.** The repository imports only `runtime_object.dart`. No Flutter Material widgets, no BuildContext.
3. **Runtime must remain the single source of truth.** All object data flows through RuntimeService. UI never caches data outside the Provider tree.
4. **Shared components belong in `shared/`.** Any widget, model, or framework component used by more than one feature page belongs in `shared/`, not in a feature folder.
5. **New features belong in `features/`.** Each new domain gets its own folder with a single `_page.dart` file following the existing pattern.

### Dependency Direction

6. **Keep dependencies one-way.** Dependencies flow top-to-bottom: UI → Framework → Service → Manager → Repository → Data. Never reverse.
7. **No cross-feature imports.** Feature pages must not import from sibling feature folders. Shared code belongs in `shared/`.
8. **No circular dependencies.** If A imports B, B must never import A (directly or transitively).

### Naming Conventions

9. **Feature pages end with `_page.dart`.** E.g., `board_page.dart`, `task_page.dart`.
10. **Models use PascalCase.** E.g., `RuntimeObject`, `NavigationItem`.
11. **Services end with `Service`.** E.g., `RuntimeService`, `RuntimeSelectionService`.
12. **Managers end with `Manager`.** E.g., `RuntimeManager`, `CommandManager`.
13. **Widgets use PascalCase with descriptive names.** E.g., `CustomAppBar`, `InspectorPanel`.

### State Management

14. **Use Provider for app-level state.** Global state is managed via `ChangeNotifierProvider`. No global singletons outside Provider.
15. **Local state stays in StatefulWidget.** Page-specific temporary state (local filter toggles, edit mode) lives in the page's State class.
16. **notifyListeners() after every mutation.** Any state change that UI consumers care about must call `notifyListeners()`.

### Testing

17. **Repository is testable in isolation.** Since it has no Flutter dependencies, unit tests can verify CRUD operations directly.
18. **UI tests use mock data.** Widget tests rely on `RuntimeRepository.generateMockObjects()` for consistent fixtures.

### Documentation

19. **Whenever the project structure changes significantly, `PROJECT_MAP.md` and `docs/ARCHITECTURE.md` must be updated together.** Both documents describe the same system from different angles: `PROJECT_MAP.md` focuses on physical file structure, `docs/ARCHITECTURE.md` focuses on logical design.
20. **Keep code comments focused on _why_, not _what_.** Obvious operations don't need comments. Complex decisions and trade-offs do.

---

## Quick Reference

### Key Files

| File | Role |
|---|---|
| `lib/main.dart` | Entry point |
| `lib/app.dart` | App configuration, Provider setup |
| `lib/shared/layout/workspace_layout.dart` | Workspace shell (navigation, toolbar, inspector, status bar) |
| `lib/runtime/runtime_service.dart` | Primary state object |
| `lib/runtime/runtime_manager.dart` | CRUD orchestration |
| `lib/runtime/runtime_repository.dart` | Data store |
| `PROJECT_MAP.md` | Physical project structure |

### Design Decisions

| Decision | Rationale |
|---|---|
| Provider over Bloc | Simplicity for current scale; ChangeNotifier is sufficient |
| In-memory repository | Easy to test, easy to replace with persistent storage later |
| Mixin for page controller | Allows any State class to adopt lifecycle hooks without inheritance conflicts |
| GlobalKey for command dispatch | Direct access to page state without requiring pages to register callbacks |
| One folder per feature | Clear ownership, easy to find and extend |