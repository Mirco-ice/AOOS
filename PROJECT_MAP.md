# AOOS Workbench v0.8 — Project Map

> **Last Updated:** 2026-07-31  
> **Version:** v0.8 (Workspace Framework)

---

## Folder Structure

```
AOOS-Workbench/
├── lib/                          # Application source code
│   ├── main.dart                 # Entry point (runApp)
│   ├── app.dart                  # MaterialApp configuration, Provider setup
│   │
│   ├── core/                     # Core infrastructure
│   │   ├── constants/
│   │   │   └── app_constants.dart    # App name, dimensions, version strings
│   │   ├── routing/
│   │   │   └── app_routes.dart       # Route path constants
│   │   └── theme/
│   │       └── app_theme.dart        # Light/dark Material themes
│   │
│   ├── features/                 # Feature pages (one folder per domain)
│   │   ├── dashboard/
│   │   │   └── dashboard_page.dart   # Overview / statistics page
│   │   ├── runtime/
│   │   │   └── runtime_page.dart     # Runtime object overview
│   │   ├── board/
│   │   │   └── board_page.dart       # Board management
│   │   ├── department/
│   │   │   └── department_page.dart  # Department management
│   │   ├── project/
│   │   │   └── project_page.dart     # Project management
│   │   ├── agent/
│   │   │   └── agent_page.dart       # Agent management
│   │   ├── task/
│   │   │   └── task_page.dart        # Task management
│   │   ├── knowledge/
│   │   │   └── knowledge_page.dart   # Knowledge base
│   │   ├── monitor/
│   │   │   └── monitor_page.dart     # System monitoring
│   │   └── settings/
│   │       └── settings_page.dart    # Application settings
│   │
│   ├── runtime/                  # Runtime Engine (data layer)
│   │   ├── runtime.dart              # Barrel export file
│   │   ├── runtime_object.dart       # RuntimeObject model, type & status enums
│   │   ├── runtime_repository.dart   # In-memory data store + mock data seeding
│   │   ├── runtime_manager.dart      # CRUD orchestration, lifecycle, error handling
│   │   ├── runtime_selection_service.dart  # Selection, filter, sort logic
│   │   └── runtime_service.dart      # Provider facade (ChangeNotifier)
│   │
│   ├── services/                 # Application services
│   │   └── app_service.dart          # General-purpose app service
│   │
│   └── shared/                     # Shared UI & framework components
│       ├── framework/                # Workspace Framework (v0.8)
│       │   ├── page_controller.dart        # PageControllerMixin (lifecycle hooks)
│       │   ├── workspace_context.dart      # WorkspaceContext (shared state)
│       │   ├── command_manager.dart        # CommandManager, WorkspaceCommand, CommandIds
│       │   └── keyboard_handler.dart       # WorkspaceKeyboardHandler, shortcuts mapping
│       │
│       ├── layout/                   # Layout composites
│       │   ├── workspace_layout.dart         # Main workspace shell
│       │   └── navigation_rail_widget.dart   # Left-side navigation rail
│       │
│       ├── models/                 # Shared data models
│       │   └── navigation_item.dart          # NavigationItem, NavigationItems collection
│       │
│       └── widgets/                # Reusable UI widgets
│           ├── breadcrumb.dart             # Breadcrumb trail
│           ├── custom_app_bar.dart         # Common AppBar
│           ├── custom_status_bar.dart      # Status bar at bottom
│           ├── inspector_panel.dart        # Right-side detail panel
│           ├── object_context_menu.dart    # Context menus for runtime objects
│           └── state_widgets.dart          # Loading / empty / error states
│
├── test/                         # Unit & widget tests
│   └── widget_test.dart
│
├── runtime_data/                 # Static runtime data (future Markdown integration)
│   ├── README.md
│   └── boards/
│       ├── main_control_board.md
│       └── simulation_board.md
│
├── linux/                        # Flutter Linux platform code
│   ├── CMakeLists.txt
│   ├── flutter/
│   └── runner/
│
├── pubspec.yaml                  # Project dependencies and metadata
├── analysis_options.dart         # Dart analyzer rules
├── .gitignore
├── PROJECT_MAP.md                # ← This file
├── docs/ARCHITECTURE.md          # Architecture reference
└── README.md                     # Project overview
```

---

## Folder Responsibilities

| Folder | Purpose |
|---|---|
| `lib/` | All application Dart source code |
| `lib/core/` | Cross-cutting infrastructure: constants, routing, theme |
| `lib/features/` | Domain-specific feature pages (Board, Task, Agent, etc.) |
| `lib/runtime/` | Runtime Engine — models, repository, manager, service |
| `lib/services/` | Application-level services |
| `lib/shared/framework/` | Workspace Framework: lifecycle, commands, keyboard, context |
| `lib/shared/layout/` | Composite layout widgets (workspace shell, navigation) |
| `lib/shared/models/` | Shared data models used by multiple features |
| `lib/shared/widgets/` | Reusable UI components |
| `test/` | Unit tests and widget tests |
| `runtime_data/` | Markdown-based runtime data (future integration target) |
| `linux/` | Flutter Linux build configuration |

---

## Feature Pages

Each feature page uses the Workspace Framework via `PageControllerMixin`:

| Page | Path | Description |
|---|---|---|
| Dashboard | `features/dashboard/` | Statistics overview |
| Runtime | `features/runtime/` | Runtime object list |
| Board | `features/board/` | Board management |
| Department | `features/department/` | Department management |
| Project | `features/project/` | Project management |
| Agent | `features/agent/` | Agent management |
| Task | `features/task/` | Task management |
| Knowledge | `features/knowledge/` | Knowledge base |
| Monitor | `features/monitor/` | System monitoring |
| Settings | `features/settings/` | Application settings |

---

## Shared Widgets

| Widget | Purpose |
|---|---|
| `CustomAppBar` | Common application bar with title and actions |
| `NavigationRailWidget` | Left-side vertical navigation |
| `InspectorPanel` | Right-side detail panel for selected objects |
| `CustomStatusBar` | Bottom status bar with counts and info |
| `Breadcrumb` | Breadcrumb trail for current location |
| `ObjectContextMenu` | Right-click context menus on runtime objects |
| `StateWidgets` | Loading, empty, and error placeholder widgets |

---

## Core Infrastructure

| Module | File | Purpose |
|---|---|---|
| Constants | `app_constants.dart` | App name, dimensions, version |
| Routing | `app_routes.dart` | Route path strings |
| Theme | `app_theme.dart` | Light and dark Material themes |

---

## Workspace Framework (v0.8)

| Component | File | Purpose |
|---|---|---|
| PageControllerMixin | `page_controller.dart` | Lifecycle hooks: onOpen, onClose, onRefresh |
| WorkspaceContext | `workspace_context.dart` | Shared state: current page, selection, filters, sort |
| CommandManager | `command_manager.dart` | Command registry and dispatch |
| WorkspaceCommand | `command_manager.dart` | Command definition (id, label, icon, callback) |
| CommandIds | `command_manager.dart` | Standard command identifiers |
| WorkspaceKeyboardHandler | `keyboard_handler.dart` | Keyboard shortcut listener and dispatcher |

---

## Runtime Engine

| Component | File | Purpose |
|---|---|---|
| RuntimeObject | `runtime_object.dart` | Core data model with id, type, status, metadata |
| RuntimeObjectType | `runtime_object.dart` | Enum: board, department, agent, project, task, etc. |
| RuntimeObjectStatus | `runtime_object.dart` | Enum: active, inactive, pending, completed |
| RuntimeRepository | `runtime_repository.dart` | In-memory store with CRUD + mock data |
| RuntimeManager | `runtime_manager.dart` | CRUD orchestration, lifecycle, error handling |
| RuntimeSelectionService | `runtime_selection_service.dart` | Selection, filter, sort operations |
| RuntimeService | `runtime_service.dart` | Provider facade combining Manager + SelectionService |

---

## Architecture Diagram

```
┌──────────────────────────────────────────────────────────────┐
│  Flutter UI                                                  │
│  ┌─────────────┬──────────────────┬────────────────────────┐ │
│  │  Navigation │   Workspace      │  Inspector             │ │
│  │  Rail       │   (Feature Page) │  Panel                 │ │
│  └─────────────┴──────────────────┴────────────────────────┘ │
│  ┌────────────────────────────────────────────────────────┐  │
│  │  Status Bar                                            │  │
│  └────────────────────────────────────────────────────────┘  │
└──────────────────────────┬───────────────────────────────────┘
                           │ depends on
┌──────────────────────────▼───────────────────────────────────┐
│  Workspace Framework                                         │
│  PageControllerMixin · WorkspaceContext                      │
│  CommandManager · KeyboardHandler                            │
└──────────────────────────┬───────────────────────────────────┘
                           │ uses via Provider
┌──────────────────────────▼───────────────────────────────────┐
│  Service Layer                                               │
│  RuntimeService (ChangeNotifier facade)                      │
└──────────────────────────┬───────────────────────────────────┘
                           │ delegates to
┌──────────────────────────▼───────────────────────────────────┐
│  Repository                                                  │
│  RuntimeRepository (in-memory store)                         │
└──────────────────────────┬───────────────────────────────────┘
                           │ future integration
┌──────────────────────────▼───────────────────────────────────┐
│  Runtime Engine                                              │
│  RuntimeObject lifecycle · CRUD · Selection · Filter · Sort │
└──────────────────────────┬───────────────────────────────────┘
                           │ future data source
┌──────────────────────────▼───────────────────────────────────┐
│  Runtime Integration                                         │
│  Markdown files in runtime_data/ → parsed → RuntimeObject   │
└──────────────────────────────────────────────────────────────┘
```

---

## Dependencies

### External (from pubspec.yaml)
- `flutter` — UI framework
- `provider` — State management (ChangeNotifierProvider)

### Internal dependency rules

```
UI pages  →  Workspace Framework  →  RuntimeService  →  RuntimeManager  →  RuntimeRepository
                                                        ↘                    ↘
                                                          RuntimeSelectionService
```

One-way only. No backward or cross-layer imports.

---

## Maintenance Note

> **Whenever the project structure changes significantly, `PROJECT_MAP.md` and `docs/ARCHITECTURE.md` must be updated together.** Both documents describe the same system from different angles: this file focuses on physical structure, the architecture document focuses on logical design.