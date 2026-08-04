# PR41 — 部門工作區 (Department Workspace) 工作報告

---
ObjectType: Report
ID: PR41
Department: Product
Status: Completed
---

## Mission

建立統一的「部門工作區 (Department Workspace)」標準，使每個部門的工作區以相同方式運作：

- 所有 Department 使用相同 Workspace。
- 進入部門工作區時，自動載入 `START_HERE.md`；不存在時改用 `README.md`。
- Reports 維持可預覽。
- 不影響既有 Board Workspace。

## Summary

完成。PR41 在既有 Conversation 工作區之上加入「工作區入口 (Workspace Entry)」區塊，統一各部門的開啟體驗：

- **入口文件解析** (`DepartmentRouter.entryDocument`)：解析順序固定為 `START_HERE.md` → `README.md`，所有部門共用同一規則。找不到入口文件時顯示空狀態提示，不中斷聊天工作區。
- **部門工作區面板** (`DepartmentWorkspace`)：置中面板頂部為可收合的工作區入口條（標題 + 檔名 + 開啟 + 展開/收合），入口內容以 `MarkdownView` 呈現；下方為原有 `WorkspacePanel`（聊天、Agent 執行、報告附件），對話/執行/報告流程完全沿用。
- **側欄部門標題可點擊**：點擊部門群組標題即開啟該部門的工作區頁籤（並同步目前部門），不需再透過個別報告進入。
- **佈局接線** (`WorkspaceLayout._buildTabContent`)：具部門名稱的 conversation 頁籤改為 `DepartmentWorkspace`；無部門名稱的頁籤維持 `WorkspacePanel` 行為。
- Missions 維持既有 Board 流程，未重複建置，符合「不影響既有 Board Workspace」。

驗證：`flutter test` 22/22 全數通過（含 3 個新增 PR41 測試）；`flutter analyze` 僅剩 3 個既有 info。

## Modified Files

- `lib/shared/services/department_router.dart` — 新增 `entryDocument(String)`：部門工作區入口解析（START_HERE → README）。
- `lib/shared/widgets/department_workspace.dart`（新增）— 部門工作區面板：入口區塊 + 既有 `WorkspacePanel`。
- `lib/shared/layout/workspace_layout.dart` — conversation 頁籤在具部門時使用 `DepartmentWorkspace`。
- `lib/shared/widgets/conversation_list_panel.dart` — `_GroupHeader` 支援 `onTap`；部門標題可點擊開啟工作區。
- `assets/i18n/en_US.json`、`zh_TW.json` — 新增 `department_workspace`、`workspace_entry`、`no_workspace_entry` 鍵。
- `test/department_workspace_test.dart`（新增）— 3 個測試：START_HERE 自動載入、README 後備、Board 不受影響 + Reports 可預覽。

## Validation

- `flutter test`：22/22 通過（新增 `department_workspace_test.dart` 3 項 + 既有 19 項，含 PR39 conversation flow、PR40 work report 測試）。
- `flutter analyze`：0 error / 0 warning / 3 info（皆為既有：`runtime_service.dart:32`、`workspace_session.dart:6`、`runtime_write_service.dart:261`）。
- 新增測試覆蓋：
  - Product（有 `START_HERE.md`）→ 入口為 START_HERE，非 README。
  - Architecture（僅 `README.md`）→ 入口後備為 README。
  - 啟動後 Board 頁籤仍在、切回後 BoardWorkspace 正常渲染；部門工作區內報告仍可於右側預覽。

## Known Issues

- 真實 Runtime (`Runtime-1.1`) 各部門目前**尚無** `START_HERE.md` 與 `Reports/` 目錄（僅 `README.md` + `00_Incoming…05_Index`）；因此真實環境下入口目前顯示 README 後備，屬 Runtime 資料整理事項，非本 PR 缺失。
- 測試環境下入口文件讀取為真實非同步 IO，需在 `runAsync` 中 pump 方會載入；預先存在的「載入中」狀態在 fake-async 下不會完成（符合 flutter_test 語意，非缺陷）。
- `RuntimeFolderService.boardFolder` 指向 `01_Governance/02_Board`，真實 Runtime 為 `01_Governance/Board`（既有不符，未列入本 PR 範圍）。
- 既有 3 個 analyze info 未處理（非本 PR 引入）。

## Next Recommendation

- 由 Runtime 端為各部門補上 `START_HERE.md`（含部門願景/目標/最近報告導覽），使入口直接呈現標準文件。
- 後續可將「工作區入口」加入 Runtime Explorer 或部門頁籤的歡迎內容，進一步降低開啟成本。
- 有需要時再處理 `boardFolder` 路徑對齊與既有 analyze info。

## Handover

- 承辦人：AOOS Agent（opencode）
- 交付物：本報告（`docs/PR41_Department-Workspace-Report.md`）+ 上述原始碼修改。
- 未提交 commit：依團隊慣例，僅在明確指示時才提交。目前工作樹含 PR40/PR41 相關未提交變更（`runtime_service.dart`、`mission_service.dart`、`runtime_write_service.dart`、`work_report_builder.dart`、`department_workspace.dart`、`department_router.dart`、`workspace_layout.dart`、`conversation_list_panel.dart`、i18n、4 個測試檔）。
