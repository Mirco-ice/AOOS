# Getting Started

> **Last Updated:** 2026-08-01

This guide walks you through prerequisites, building, running, and testing the AOOS Workbench.

---

## Prerequisites

- **Flutter** (stable channel) with the Linux desktop toolchain enabled
- **Linux** desktop (the Workbench is a Linux desktop application)
- **zenity** — used by the native folder picker for selecting a Runtime folder
- **Ollama** — optional, for local LLM integration
- A **Runtime Root** — a Markdown-based Runtime folder on your machine (see [docs/Runtime.md](Runtime.md))

---

## Setup

Clone the repository:

```bash
git clone https://github.com/Mirco-ice/AOOS.git
cd AOOS
```

Install dependencies:

```bash
flutter pub get
```

---

## Build & Run

Run on Linux:

```bash
flutter run -d linux
```

On first launch, use the folder picker to select your Runtime Root. The Workbench reads the Runtime from that folder.

---

## Analyze

```bash
flutter analyze
```

Must pass with zero errors and zero warnings.

---

## Test

```bash
flutter test
```

---

## Project Structure

```
lib/           Application source code (Flutter)
assets/        Static assets (localization)
linux/         Flutter Linux platform code
test/          Unit & widget tests
docs/          Project documentation
```

See [Architecture.md](Architecture.md) for the layered architecture and engineering rules.
