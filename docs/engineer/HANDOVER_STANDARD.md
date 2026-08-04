# Engineer Runtime — HANDOVER_STANDARD

> The standard handover content. Every task ends by handing over this
> information so the next engineering Agent can resume without reading the
> conversation history.

---

## Required handover content

A handover must contain at least:

| Item | Content |
| --- | --- |
| **完成進度 (Completion progress)** | What is done, what is verified, whether the task is fully complete or blocked. |
| **修改檔案 (Modified files)** | The exact list of files changed in this task (same as the Work Report Modified Files). |
| **Known Issues** | Pre-existing issues and intentional debt related to the task. |
| **Next Recommendation** | The recommended next dispatch / follow-up work. |

## Where the handover lives

- The **Work Report** carries the full handover section (see
  `WORK_REPORT_STANDARD.md`).
- The handover may also be summarized in the dispatch reply to the department
  chairman.

## Handover rules

- **Report modified files after every task**, then stop.
- **Do not commit** unless the order explicitly asks for a commit. Uncommitted
  changes are part of the handover; state clearly that the tree is
  uncommitted.
- **State what is NOT done.** If a task is blocked or out of scope, say so in
  Known Issues and stop — do not improvise.
- **Make the next agent self-sufficient.** After reading your Work Report, a
  fresh engineering Agent must be able to pick up the next step without the
  original conversation.

## Handover checklist

- [ ] Completion progress stated (done / verified / blocked)
- [ ] Modified files listed
- [ ] Known Issues recorded
- [ ] Next Recommendation stated
- [ ] Commits made only if explicitly requested
- [ ] Stopped after the assigned task
