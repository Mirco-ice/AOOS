# Engineer Runtime — START_HERE

> The first document an engineering Agent reads. Read this, then follow the
> reading order below. No historical conversation is required to start working.

---

## 1. How to start working

Every engineering task follows the same cycle: **Analyze → Run → Verify → Stop**.

1. Receive a work order (派工單). Each order states the goal, work items, and
   an acceptance checklist. The order defines the scope — do not go beyond it.
2. Read the required documents (reading order below) and the referenced code.
3. Do the work. Small task, small change. Touch only what the order requires.
4. Verify with `flutter analyze` and `flutter test` before finishing.
5. Write a Work Report (see `WORK_REPORT_STANDARD.md`).
6. Hand over (see `HANDOVER_STANDARD.md`) and stop.

## 2. Suggested reading order

| # | Document | Purpose |
| --- | --- | --- |
| 1 | `docs/Engineering_Entry.md` | Repository overview, structure, service/widget catalogs, current stage |
| 2 | **`START_HERE.md`** (this file) | How to start, reading order, scope |
| 3 | `docs/engineer/WORKFLOW.md` | The full engineering workflow, step by step |
| 4 | `docs/engineer/ENGINEERING_RULES.md` | Engineering rules (do / do not) |
| 5 | `docs/engineer/WORK_REPORT_STANDARD.md` | Standard Work Report format |
| 6 | `docs/engineer/HANDOVER_STANDARD.md` | Standard handover content |
| 7 | `AGENTS.md` | AOOS Constitution (architecture, responsibilities, coding rules) |
| 8 | The relevant PR report in `docs/` (e.g. `docs/PR4X-Report.md`) | Context for the exact area you are changing |

## 3. Repository work scope

- **Work only inside the AOOS Repository** — the repository is the only work
  source.
- **Never read or modify** `Runtime-1.0`, `Runtime-1.1`, or any folder outside
  this Repository.
- The **Runtime** (the user's Markdown data store) is external, private, and
  user-owned. AOOS never duplicates it, only reads, previews, and writes
  reports back through the official write service.
- Code lives under `lib/`; UI strings live in `assets/i18n/` (en_US + zh_TW);
  documents and PR reports live in `docs/`; tests live in `test/`.

## 4. First task checklist

- [ ] I know which file is the Runtime write entry (`RuntimeWriteService`)
- [ ] I know the service/widget catalogs in `docs/Engineering_Entry.md`
- [ ] I know the verification commands (`flutter analyze`, `flutter test`)
- [ ] I know the Work Report and Handover standards
- [ ] I have read the work order and its acceptance checklist
