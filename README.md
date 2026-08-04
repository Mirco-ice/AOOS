# AOOS — AI Organization Operating System

> Runtime-first operating system for AI organizations.

AOOS is a desktop workbench for operating an AI organization through a single, shared **Runtime**.

Instead of managing individual AI agents in isolated conversations, AOOS manages an entire organization composed of:

- Board
- Departments
- Missions
- Objects
- Knowledge
- Reports
- Workflows

Every AI operates on the same Runtime, so information flows across the organization instead of remaining trapped inside individual chat sessions.

---

## Philosophy

AOOS separates the system into two layers.

### AOOS

- Open source
- Flutter desktop
- User interface
- Runtime Explorer
- Department Workspace
- Board Workspace

### Runtime

- Private
- Markdown based
- User owned
- Organizational knowledge
- Missions
- Reports
- Objects

The Runtime is **not included** in this repository. This repo contains AOOS only.

---

## Features

- Runtime Explorer
- Department Workspace
- Board Workspace
- Runtime Guard
- Runtime Metadata
- Runtime Relations
- Markdown Runtime
- Ollama Integration
- Multi-Department Workflow

---

## Architecture

```
Workbench
      │
      ▼
Runtime
      │
 ├── Governance
 ├── Objects
 ├── Knowledge
 ├── Workspace
 ├── Interfaces
 └── Missions
```

See [docs/Architecture.md](docs/Architecture.md) for the full architecture reference.

---

## Getting Started

See [docs/GettingStarted.md](docs/GettingStarted.md) for prerequisites, installation, and first run.

---

## Tech Stack

- Flutter
- Dart
- Linux Desktop
- Markdown Runtime
- Ollama
- Local LLM

---

## Documentation

- [docs/Engineering_Entry.md](docs/Engineering_Entry.md) — Engineering onboarding: overview, structure, workflow, rules, current stage
- [docs/engineer/START_HERE.md](docs/engineer/START_HERE.md) — Engineer Runtime entry: start here, reading order, scope
- [docs/Architecture.md](docs/Architecture.md) — Layered architecture, data flow, engineering rules
- [docs/Runtime.md](docs/Runtime.md) — The Runtime: structure, ownership, and conventions
- [docs/GettingStarted.md](docs/GettingStarted.md) — Install, build, and run
- [docs/Roadmap.md](docs/Roadmap.md) — Current status and roadmap
- [docs/FAQ.md](docs/FAQ.md) — Frequently asked questions

---

## Current Status

**Version:** v0.x

### Implemented

- Runtime Explorer
- Runtime Guard
- Department Snapshot
- Runtime Metadata
- Runtime Relations

### In Progress

- Mission System
- Runtime Objects
- Board Decision Workflow

---

## Roadmap

- Runtime Graph
- Timeline
- Search
- Plugin System
- Multi Runtime
- Cloud Sync

See [docs/Roadmap.md](docs/Roadmap.md) for details.

---

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for contribution guidelines, and
[CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) for our community standards.

---

## Security

Report security issues to the maintainers — see [SECURITY.md](SECURITY.md).

---

## Changelog

See [CHANGELOG.md](CHANGELOG.md) for release history.

---

## License

[Apache 2.0](LICENSE)
