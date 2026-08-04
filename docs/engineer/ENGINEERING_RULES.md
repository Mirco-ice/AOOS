# Engineer Runtime — ENGINEERING_RULES

> The engineering rules for the AOOS Repository. These are binding; a Work
> Report must state any deviation as a Known Issue.

---

## Do

- **Repository is the only work source.** Work only inside the AOOS
  Repository. Never read or modify `Runtime-1.0`, `Runtime-1.1`, or anything
  outside it.
- **Prefer extending existing Services.** If a capability exists, extend it.
  Check the service/widget catalogs in `docs/Engineering_Entry.md` first.
- **Never create duplicate capabilities.** Before adding a service, widget, or
  model, confirm nothing already does the job. If a duplicate is discovered,
  record it in the Work Report — do not refactor it in the same order.
- **Work Report is a required output.** Every task ends with a Markdown Work
  Report (see `WORK_REPORT_STANDARD.md`).
- **Runtime is the only source of truth.** Workbench never duplicates Runtime
  data. Markdown belongs to the Runtime; write through the official entry
  (`RuntimeWriteService`).
- **Small task. Small change. Small commit.** One task = one coherent change.
- **Analyze → Run → Verify → Stop.** Finish with verification, then stop.

## Do not

- **Do not redesign the Runtime.** No new data models, no new workflow
  systems, no new write entry points.
- **Do not add features outside the dispatch.** Documentation/cleanup orders
  add no features.
- **Do not refactor in a non-refactor order.** Unification/consolidation is
  its own explicit work order.
- **Do not commit unless explicitly instructed.** Commits happen only on
  explicit instruction.
- **Do not read or modify the user's Runtime data.** It is private and
  external to the Repository.

## Code conventions

- Follow the surrounding code style; no new comments unless they explain *why*.
- Verify with `flutter analyze` (must report 0 errors / 0 warnings / 0 info)
  and `flutter test` before finishing.
- Keep dependencies one-way and in `lib/`: `shared/` for shared components,
  existing `features/`/`runtime/` folders for their established roles.
- UI strings go into `assets/i18n/` (en_US + zh_TW), never hardcoded.

## Reporting

- Modified files must be reported after every task.
- Duplicate capabilities and pre-existing issues are recorded in the Work
  Report Known Issues section.
- Handover per `HANDOVER_STANDARD.md`.
