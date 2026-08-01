# Contributing to AOOS

Thank you for contributing to AOOS. This guide describes how to contribute to the AOOS Workbench repository.

---

## Repository Structure

- **AOOS Workbench** — the open-source Flutter desktop UI in this repository
- **Runtime** — private, user-owned, Markdown-based; not part of this repository

The Workbench displays the Runtime and dispatches work. The Runtime is never duplicated by the Workbench, and the Workbench never creates another Runtime.

---

## Development Setup

1. Install Flutter (stable) with the Linux desktop toolchain.
2. Clone the repository.
3. Run `flutter pub get`.
4. Run `flutter analyze` — must pass with zero errors and zero warnings.

See [docs/GettingStarted.md](docs/GettingStarted.md) for full setup instructions.

---

## How to Contribute

### Issues

- Search existing issues before opening a new one.
- Provide steps to reproduce, expected behavior, and actual behavior.

### Pull Requests

1. Keep changes **small and focused**. One task = one PR.
2. Modify only the files required by the task.
3. Prefer extending existing widgets and services over rewriting.
4. Every task should end with a Markdown report describing the change.
5. Run `flutter analyze` before submitting.
6. Report the modified files in the PR description.

---

## Engineering Rules

- The Runtime is the only source of truth.
- The Workbench never duplicates Runtime data.
- Never redesign the Runtime.
- Never create duplicate data models.
- Never introduce another workflow system.
- Keep dependencies one-way: UI → Framework → Service → Manager → Repository → Data.
- Ask before architectural changes.

See [docs/Architecture.md](docs/Architecture.md) for the full architecture reference and engineering rules.

---

## Code of Conduct

All contributors must follow our [Code of Conduct](CODE_OF_CONDUCT.md).

---

## License

By contributing, you agree that your contributions are licensed under the [Apache 2.0 License](LICENSE).
