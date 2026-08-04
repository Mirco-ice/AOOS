# Engineer Runtime — WORKFLOW

> The complete engineering workflow. Every task goes through these steps in
> order. Stop when the task is complete.

```
接工單 (Receive work order)
    ↓
閱讀必要文件 (Read required documents)
    ↓
修改程式 (Modify code)
    ↓
驗證 (Verify)
    ↓
產生 Work Report (Produce Work Report)
    ↓
交接 (Handover)
```

---

## 1. 接工單 (Receive work order)

- Each work order (派工單) is a PR with: 背景 (background), 工作目標 (goal),
  工作內容 (work items), 驗收 (acceptance checklist), and 回報 (report
  requirements).
- **Scope is fixed by the order.** Do not add features, do not refactor
  unrelated code, do not redesign the Runtime.
- Read the entire order before starting.

## 2. 閱讀必要文件 (Read required documents)

Follow the reading order in `docs/engineer/START_HERE.md`, then read the code
referenced by the order:

- The relevant PR report in `docs/` for the area being changed.
- The service/widget catalogs in `docs/Engineering_Entry.md`.
- Prefer **existing Services**. Before writing a new service or widget, check
  the catalogs for something that already does the job.

## 3. 修改程式 (Modify code)

- Touch only the files the order requires ("Modify only requested files").
- Small task, small change. One task = one coherent change.
- Follow existing conventions: mimic surrounding code, reuse libraries already
  in `pubspec.yaml`, no new state-management or workflow systems.
- Do **not** add comments unless they explain *why*.
- Record every file you change — it becomes the Modified Files list.

## 4. 驗證 (Verify)

Always run, in order:

```bash
flutter analyze
flutter test
```

- `flutter analyze` must pass with **0 errors / 0 warnings / 0 info**.
- `flutter test` must pass. When a change alters behavior, add a focused test
  following the patterns in the existing test files (fixtures built inside
  `tester.runAsync`; desktop-size surface).
- Record the exact results in the Work Report Validation section.

## 5. 產生 Work Report (Produce Work Report)

- Every task ends with a Markdown Work Report. Use the standard format in
  `docs/engineer/WORK_REPORT_STANDARD.md`.
- Save the report under `docs/` (e.g. `docs/PR4X-Report.md`).

## 6. 交接 (Handover)

- Hand over per `docs/engineer/HANDOVER_STANDARD.md`: completion progress,
  modified files, Known Issues, Next Recommendation.
- Report modified files, then **stop**.

---

## When to stop

- The assigned task is complete and verified.
- The Work Report is written.
- If a task cannot be finished (blocked, out of scope, needs approval),
  report the blocker in the Work Report and stop — do not improvise beyond the
  order.
