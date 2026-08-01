# AI Assistant Guide — AOOS Workbench v0.8

> **Purpose:** Primary onboarding document for AI assistants working on this project.
> **Last Updated:** 2026-07-31

---

## Table of Contents

1. [Project Overview](#project-overview)
2. [Inspection Strategy](#inspection-strategy)
3. [Folder Ownership](#folder-ownership)
4. [Development Workflow](#development-workflow)
5. [Task Planning](#task-planning)
6. [Coding Conventions](#coding-conventions)
7. [Architecture Summary](#architecture-summary)
8. [Editing Rules](#editing-rules)
9. [Verification Process](#verification-process)

---

## Project Overview

AOOS Workbench is a Linux desktop application built with Flutter for managing autonomous operational objects (boards, departments, agents, projects, tasks, knowledge bases) through a unified workspace interface.

**Key characteristics:**
- **Framework:** Flutter (Dart), Linux Desktop only
- **State Management:** Provider (ChangeNotifier pattern)
- **Architecture:** Layered, one-way dependencies (UI → Framework → Service → Manager → Repository → Data)
- **External Dependencies:** `flutter`, `provider`

---

## Inspection Strategy

Every new task must inspect files in this exact order:

| Order | File | Purpose |
|---|---|---|
| 1 | `README.md` | Project overview, quick start |
| 2 | `PROJECT_MAP.md` | Physical folder structure, file responsibilities, architecture diagram |
| 3 | `docs/ARCHITECTURE.md` | Layered architecture, data flow, dependency rules, engineering rules |
| 4 | `docs/AI_GUIDE.md` | This file — workflow conventions for AI assistants |

**Only after** reading these four files, inspect the feature folder related to the task.

**Never** recursively inspect the entire `lib/` directory unless explicitly requested by the user.

---

## Folder Ownership

| Folder | Owner | Modify When |
|---|---|---|
| `lib/core/` | Infrastructure team | Adding app-wide constants, routes, or theme changes |
| `lib/features/` | Feature owners | Implementing or extending a specific domain page |
| `lib/runtime/` | Data layer team | Changing data models, repository, or runtime services |
| `lib/services/` | Service team | Adding application-level services |
| `lib/shared/framework/` | Framework team | Modifying workspace infrastructure (lifecycle, commands, keyboard) |
| `lib/shared/layout/` | Layout team | Changing workspace shell or navigation structure |
| `lib/shared/models/` | Models team | Adding shared data models used by multiple features |
| `lib/shared/widgets/` | Widgets team | Creating or modifying reusable UI components |
| `test/` | All teams | Adding tests for changed code |
| `runtime_data/` | Data team | Managing markdown-based runtime data |
| `docs/` | Documentation team | Updating project documentation |

**Rule:** Each feature folder (`features/board/`, `features/task/`, etc.) is independent. Never import from one feature folder into another.

---

## Development Workflow

### Standard Workflow

1. **Read** the four inspection documents (see [Inspection Strategy](#inspection-strategy))
2. **Identify** the affected feature folder
3. **Plan** the required changes (see [Task Planning](#task-planning))
4. **Edit** only the minimum files required
5. **Verify** with the three verification commands (see [Verification Process](#verification-process))

### Adding a New Feature Page

1. Create a new folder under `lib/features/<name>/`
2. Create `<name>_page.dart` following existing page patterns
3. The page must use `PageControllerMixin` for lifecycle hooks
4. Register the route in `lib/core/routing/app_routes.dart` if needed
5. Add navigation entry to `lib/shared/models/navigation_item.dart` if it should appear in the rail

### Extending an Existing Feature

1. Read the existing `<feature>_page.dart` file
2. Add new functionality by extending, not rewriting
3. If shared code is needed, move it to `shared/` — do not duplicate across features

---

## Task Planning

Before editing any code, follow this planning process:

### Step 1: Identify Affected Feature

Determine which domain the task touches:
- Is it a UI change? → Check `features/` or `shared/widgets/`
- Is it a data change? → Check `runtime/`
- Is it a framework change? → Check `shared/framework/`
- Is it a layout change? → Check `shared/layout/`

### Step 2: List Required Files

Create a minimal file list. Only open files that must be read or modified.

### Step 3: Keep Context Focused

- Do not open unrelated folders
- Do not read files outside the inspection scope
- Limit context to the task boundary

### Example Planning Template

```
Task: [description]
Affected feature: [feature name]
Files to inspect: [list]
Files to modify: [list]
Estimated impact: [low/medium/high]
```

---

## Coding Conventions

### Naming Conventions

| Element | Convention | Example |
|---|---|---|
| Feature pages | `<name>_page.dart` | `board_page.dart`, `task_page.dart` |
| Models | PascalCase | `RuntimeObject`, `NavigationItem` |
| Services | Suffix `Service` | `RuntimeService`, `RuntimeSelectionService` |
| Managers | Suffix `Manager` | `RuntimeManager`, `CommandManager` |
| Widgets | PascalCase descriptive | `CustomAppBar`, `InspectorPanel` |
| Constants | `app_*` prefix | `app_constants.dart` |
| Routes | `app_*` prefix | `app_routes.dart` |

### Code Style

- Follow Dart's official style guide (enforced by `flutter analyze`)
- Use meaningful variable and function names
- Keep functions focused and single-purpose
- Comments explain _why_, not _what_

### State Management Rules

- App-level state: Provider with ChangeNotifier
- Local page state: `StatefulWidget` State class
- Call `notifyListeners()` after every mutation that UI consumers care about
- No global singletons outside Provider

---

## Architecture Summary

### Layer Stack (top to bottom)

```
Presentation Layer     →  lib/features/
Workspace Framework    →  lib/shared/framework/
Service Layer          →  lib/runtime/runtime_service.dart
Manager Layer          →  lib/runtime/runtime_manager.dart, runtime_selection_service.dart
Repository Layer       →  lib/runtime/runtime_repository.dart
Data Layer             →  lib/runtime/runtime_object.dart
```

### Dependency Direction

Dependencies flow **one-way, top-to-bottom only**:

```
UI pages  →  Framework  →  Service  →  Manager  →  Repository  →  Data
```

**Forbidden:**
- Backward dependencies (lower layer importing upper layer)
- Cross-layer dependencies (skipping a layer)
- Circular dependencies
- Cross-feature imports

### Key Architectural Decisions

| Decision | Rationale |
|---|---|
| Provider over Bloc | Simplicity for current scale |
| In-memory repository | Easy to test, easy to replace later |
| Mixin for page controller | No inheritance conflicts with State classes |
| GlobalKey for command dispatch | Direct state access without callback registration |
| One folder per feature | Clear ownership and boundaries |

### For detailed architecture reference

See [`docs/ARCHITECTURE.md`](./ARCHITECTURE.md) for:
- Complete data flow diagrams
- Event flow channels
- Repository pattern details
- Workspace layout structure
- Engineering rules (full list of 20 rules)

---

## Editing Rules

### Core Principles

1. **Modify the minimum number of files.** Each change should touch only what is required.
2. **Never rewrite completed modules.** Extend or patch; do not replace working code.
3. **Preserve existing architecture.** Do not introduce new layers, patterns, or dependency directions.
4. **Prefer extending existing code.** Add new methods or classes rather than modifying established ones.
5. **Keep business logic outside widgets.** Feature pages render and capture input only. Logic belongs in `runtime/` or `services/`.
6. **Keep dependencies one-way.** Never create backward, cross-layer, or circular imports.

### File Modification Priority

When a change is needed, prefer modifying files in this order:

1. Add a new file (if the change is additive)
2. Extend an existing file (add methods, do not rewrite)
3. Modify configuration (constants, routes, navigation items)
4. As a last resort, modify core framework files

### What NOT to Do

- Do not modify `lib/shared/framework/` unless the task explicitly requires framework changes
- Do not modify `lib/runtime/runtime_object.dart` unless adding new object types
- Do not change the workspace layout structure without explicit request
- Do not introduce new external dependencies without justification
- Do not move files between folders

---

## Verification Process

After completing any code change, run these commands in order:

### 1. Static Analysis

```bash
flutter analyze
```

Must pass with zero errors and zero warnings.

### 2. Test Suite

```bash
flutter test
```

All existing tests must pass. If a test fails after your change, your code is likely wrong — fix the code, not the test.

### 3. Runtime Launch

```bash
flutter run -d linux
```

The application must launch without runtime errors. Verify the affected feature works as expected.

### Verification Rules

- If any command fails, investigate and fix before proceeding
- Do not add new verification steps beyond these three unless required
- Do not perform unnecessary file searches after verification passes
- If verification passes, the task is complete

---

## Quick Reference

### Documentation Files

| File | When to Read |
|---|---|
| `README.md` | Every task — project overview |
| `PROJECT_MAP.md` | Every task — file locations and responsibilities |
| `docs/ARCHITECTURE.md` | When architecture rules or data flow are relevant |
| `docs/AI_GUIDE.md` | This file — workflow and conventions |

### Key Entry Points

| File | Role |
|---|---|
| `lib/main.dart` | Application entry point |
| `lib/app.dart` | MaterialApp config, Provider setup |
| `lib/shared/layout/workspace_layout.dart` | Workspace shell |
| `lib/runtime/runtime_service.dart` | Primary state object |

### Feature Pages

| Page | Path |
|---|---|
| Dashboard | `lib/features/dashboard/dashboard_page.dart` |
| Runtime | `lib/features/runtime/runtime_page.dart` |
| Board | `lib/features/board/board_page.dart` |
| Department | `lib/features/department/department_page.dart` |
| Project | `lib/features/project/project_page.dart` |
| Agent | `lib/features/agent/agent_page.dart` |
| Task | `lib/features/task/task_page.dart` |
| Knowledge | `lib/features/knowledge/knowledge_page.dart` |
| Monitor | `lib/features/monitor/monitor_page.dart` |
| Settings | `lib/features/settings/settings_page.dart` |

---

> **Note:** This guide supplements, not replaces, [`PROJECT_MAP.md`](../PROJECT_MAP.md) and [`docs/ARCHITECTURE.md`](./ARCHITECTURE.md). When in doubt about architecture or file structure, consult those documents first.