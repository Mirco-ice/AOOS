# Engineer Runtime — WORK_REPORT_STANDARD

> The standard Work Report format. Every task produces a Markdown Work Report
> following this structure. It is the required deliverable of every task.

---

## File location and name

- Reports live in `docs/` (e.g. `docs/PR42-Report.md`).
- Naming: `docs/PR<number>-Report.md`, or a descriptive
  `docs/<PR>-<ShortName>-Report.md` when the order has a title.

## Metadata header

Every report starts with a YAML front-matter block:

```markdown
---
ObjectType: Report
ID: <PR number, e.g. PR44>
Department: <dispatching department, e.g. Product>
Status: Completed
---
```

## Required sections

A Work Report must contain all of the following sections, in order:

| Section | Content |
| --- | --- |
| **Work Report / Summary** | What was accomplished, the decision taken, and why. Restate the order's goal and confirm completion. |
| **Modified Files** | Every file changed (added / modified / deleted), one per bullet, with a short description. Include docs and tests. |
| **Validation** | Verification evidence: `flutter analyze` result, `flutter test` result (count passed/failed), and the acceptance checklist with each item checked. |
| **Known Issues** | Pre-existing issues, intentional debt, and anything not fixed in this task. Be explicit about what is deferred and why. |
| **Next Recommendation** | The concrete next dispatch / follow-up work. |
| **Handover** | Progress status, deliverables, and any notes the next agent needs. |

## When the order requires extra records

If the dispatch asks for specific records (e.g. "保留原因", "修改原因",
"相容策略", "重複能力紀錄"), add them as their own subsections under the
summary. Do not drop the standard six sections.

## Quality rules

- **Truthful.** Only claim what was actually done and verified. Never write
  "Saved"/"Passed" for something that was not.
- **Concise.** Each section states facts; no filler.
- **Reproducible.** Validation lists the exact commands and results.
- **Complete.** Modified Files must match the diff; Known Issues must be
  honest; Handover must let the next agent resume without history.
