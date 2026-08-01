# AOOS Constitution

## Architecture

Runtime
↓
Workbench
↓
Agent

## Responsibilities

### Runtime

- Single Source of Truth
- Stores operational data
- Markdown is Runtime data
- Never contains UI

### Workbench

- Operation interface
- Presentation layer
- Dispatches work
- Displays Runtime
- Never creates another Runtime

### Agent

- Execution engine
- Reads Runtime
- Produces Markdown reports
- Saves results back to Runtime

## Core Principles

- Runtime is the only source of truth.
- Workbench never duplicates Runtime.
- Agent executes but does not own data.
- Markdown belongs to Runtime.
- Every task should end with a Markdown report.
- Small Task.
- Small Commit.
- One Task = One Commit.
- Analyze → Run → Verify → Stop.

## Coding Rules

- Never redesign Runtime.
- Never create duplicate data models.
- Never introduce another workflow system.
- Modify only requested files.
- Prefer extending existing widgets.
- Ask before architectural changes.
- Always run flutter analyze before completion.
- Report modified files after every task.
- Stop after completing the assigned task.

## Product Goal

The goal of AOOS Workbench is not to build another Runtime.

The goal is to allow the chairman to dispatch work to any department in less than 30 seconds and receive a Markdown report automatically.
