# The AOOS Runtime

> **Last Updated:** 2026-08-01

The Runtime is the single source of truth for an AOOS organization. It holds all organizational data as **Markdown files** on the user's own machine.

The Runtime is **private and user-owned**. It is not part of this repository. The AOOS Workbench connects to a Runtime folder selected by the user; the repository only ships the Workbench.

---

## What the Runtime Stores

- **Governance** — Board structure, rules, and standing decisions
- **Board** — Board workspace, meetings, and dispositions
- **Departments** — Department workspaces with their own folders
- **Missions** — Assigned work and mission state
- **Objects** — Runtime objects with metadata
- **Knowledge** — Organizational knowledge base
- **Reports** — Markdown reports produced by agents
- **Workflows** — Multi-department workflow state

---

## Runtime Layout

A Runtime Root follows a numbered folder convention:

```
Runtime Root/
├── START_HERE.md                  # Boot entry point
├── 00_Core/                       # Runtime specification & structure
├── 01_Governance/                 # Governance rules
│   └── 02_Board/                  # Board workspace
│       ├── README.md
│       ├── Board.md
│       ├── Meeting/
│       └── Disposition/
└── 04_Workspace/                  # Department workspaces
    └── Departments/
        └── <Department>/
            ├── README.md
            ├── Current.md         # Live department snapshot
            ├── 00_Incoming/
            ├── 01_Working/
            ├── 02_Review/
            ├── 03_Completed/
            └── Reports/
```

Only the folders and files described by the Runtime specification are used. The Workbench never scans the Runtime as a whole.

---

## Ownership & Rules

- The Runtime is **user-owned**; the Workbench never owns Runtime data.
- The Workbench **displays** the Runtime and **dispatches work**; it never creates another Runtime.
- Agents **read** the Runtime, produce Markdown reports, and **save results back** to the Runtime.
- Markdown is Runtime data. Reports and snapshots are stored as Markdown files.
- The Workbench is read-only for browsing; writes happen only for dispatched work and reports.

---

## Data Flow

```
Runtime (Markdown files)
   ↓ read
Workbench (displays & dispatches)
   ↓ dispatch
Agent (executes)
   ↓ Markdown report
Runtime (saved back)
```

The Runtime is the only source of truth. The Workbench never duplicates Runtime data, and every task ends with a Markdown report saved to the Runtime.

---

## How the Workbench Connects

When the Workbench starts, it boots from the Runtime Root:

1. Read `START_HERE.md` to build the boot plan.
2. Load the Board workspace: `01_Governance` → `02_Board` → departments.
3. Departments contribute their `README.md` and `Current.md` snapshot only.
4. History is never read: `01_Working`, `02_Review`, `03_Completed` and `Reports` are not scanned by the Board loader.

See [Architecture.md](Architecture.md) for the technical data flow.
