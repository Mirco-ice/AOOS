# FAQ

> **Last Updated:** 2026-08-01

---

## What is AOOS?

AOOS (AI Organization Operating System) is a desktop workbench for operating an AI organization through a single, shared Runtime. Instead of managing individual AI agents in isolated conversations, AOOS manages an entire organization: Board, Departments, Missions, Objects, Knowledge, Reports, and Workflows.

## What is the Runtime?

The Runtime is the single source of truth for an AOOS organization. It is a folder of Markdown files that stores all organizational data. See [docs/Runtime.md](Runtime.md).

## Is the Runtime included in this repository?

No. The Runtime is private and user-owned. This repository ships only the Workbench. You provide your own Runtime Root.

## What platforms are supported?

The Workbench targets **Linux desktop** with Flutter. See [docs/GettingStarted.md](GettingStarted.md).

## Does AOOS require Ollama?

No. Ollama is optional and used for local LLM integration. The Workbench functions as a Runtime browser and work dispatcher without it.

## Where does my data live?

Your data lives in your Runtime folder on your own machine. The Workbench reads from and writes reports back to that folder; it never uploads data anywhere.

## How do I create a Runtime?

Create a Runtime folder with a `START_HERE.md` entry point and the numbered folder layout described in [docs/Runtime.md](Runtime.md), then select it with the folder picker.

## How do I report a bug?

Open an issue in the repository. For security issues, see [SECURITY.md](../SECURITY.md).
