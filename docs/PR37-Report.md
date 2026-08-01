# PR37 Report: Runtime Loader Foundation

## Summary

PR37 delivers AOOS's first Runtime *loading* capability. Until now the app could browse a Runtime folder, read the Board and work a Department, but nothing opened and indexed a Runtime as a whole. This PR adds that loader: open an existing Runtime directory, validate its structure, build an in-memory Runtime Index, and populate the Runtime Explorer from that index.

Scope is deliberately minimal and read-only. No Search (replaced mid-session per dispatch), no Timeline, Graph, OCR, desktop automation, or runtime editing. The Runtime structure, metadata, relations, writer and guard were not modified.

## Modified Files

| File | Change |
| --- | --- |
| `lib/shared/services/runtime_loader_service.dart` | **NEW** — core loader: singleton `ChangeNotifier` with `RuntimeLoadStatus { none, loading, loaded, error }` |
| `lib/shared/widgets/runtime_explorer.dart` | Wired to the loader: Open Runtime action, status strip, loading/error states, validation-error dialog, Objects/Folders views |
| `assets/i18n/en_US.json` | 8 new loader keys |
| `assets/i18n/zh_TW.json` | 8 new loader keys |

## Loading Architecture

`RuntimeLoaderService` follows the existing app pattern of singleton `ChangeNotifier` services (`RuntimeRelationService.instance`, `RuntimeFolderService.instance`).

```
User picks folder (native picker)
        │
        ▼
RuntimeLoaderService.openRuntime()
        │  openFolderPicker() → path
        ▼
RuntimeLoaderService.load(path)
        │  validate()           → structural checks
        │  _buildIndex(path)    → in-memory Runtime Index
        ▼
RuntimeLoadStatus.loaded   │   RuntimeLoadStatus.error (+ message)
```

### Validation (`validate()`)

A folder is a valid Runtime when it exists, is a directory, contains `START_HERE.md`, and contains every required top-level folder from the official `Runtime_Structure.md` spec:

- `00_Core`
- `01_Governance`
- `02_Objects`
- `04_Workspace`

Validation is read-only; nothing on disk is touched. Failures return a list of human-readable problems which surface in the Explorer error panel and dialog.

### Index (`_buildIndex()`)

Only the official object locations are ever read (the Runtime is never scanned as a whole):

- `01_Governance/02_Board` (recursively)
- `02_Objects` (recursively)
- `04_Workspace/Departments/<dept>/Current.md`
- `04_Workspace/Departments/<dept>/Reports` (recursively)

A file becomes an Object only when its `---` metadata block declares a non-empty `ObjectType` and `ID` (the app-wide `RuntimeMetadataService` standard). Each `RuntimeIndexEntry` holds only locator data: `id`, `objectType`, `relativePath`, `metadata`, `relations` (from the `Related` field). No Markdown body is kept. Entries are sorted by object type, then ID.

The loader resets to `none` whenever the selected folder changes outside the loader, so stale index state never survives a folder switch.

## Explorer Integration

- Header now has an **Open Runtime** action (`Icons.folder_open`) that calls `openRuntime()`; a failed validation shows a dialog with the exact reason.
- A thin **status strip** reports the loader state (loading / loaded with object count / error).
- The body is loader-status-driven: loading spinner, error panel with retry, or the loaded view.
- The loaded view has two modes:
  - **Runtime Objects** — read directly from `RuntimeLoaderService.instance.index`, grouped by Object Type. **Nothing is hardcoded**; tapping an object selects and previews its Markdown file.
  - **Folders** — the existing read-only filesystem tree, unchanged.

## Verification

- `flutter analyze` — clean (only the 2 pre-existing info lints in `runtime_service.dart:32` and `workspace_session.dart:6`, left untouched).
- `flutter build linux --release` — builds successfully.
- `flutter test test/runtime_loader_tmp_test.dart` — temporary end-to-end loader test against a spec-compliant fixture (`/tmp/opencode/runtime-search-test/`, now completed with `00_Core` and `01_Governance`): validation accepts a complete Runtime, rejects an invalid folder, indexes M-00018/T-00001/R-001 with correct types and relations, and reports `error` status on failure. **All 4 passed** (temporary test removed after run).
- `flutter test test/widget_test.dart` — pre-existing failure (RenderFlex overflow in `workspace_panel.dart:195` at the test window size); fails identically on the clean base commit, not introduced by this PR.

## Known Limitations

- Real user runtimes (e.g. `/media/mirco-ice/wei/Markdown/Runtime-1.0`, `Runtime-1.1`, `/media/mirco-ice/wei/hanaagent`) use a legacy metadata format without `ObjectType`/`ID` blocks, so **no objects are indexable there**; the loader will still open and validate them, but the Objects view will be empty while the Folders tree works.
- GUI/desktop automation is explicitly out of scope for this PR, so the picker flow was verified through the unit test path rather than the native dialog.
- No `gh` CLI/token available; branch pushed to `origin/pr37-runtime-loader-foundation` for PR creation.

## Commit

`219806e` PR37: Runtime Loader Foundation - open, validate and index a Runtime

Task complete — stopping here per constitution (no PR38 work started).
