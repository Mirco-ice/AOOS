import 'dart:io';

import 'package:flutter/foundation.dart';

import 'runtime_folder_service.dart';
import 'runtime_loader_service.dart';
import 'runtime_settings_service.dart';

/// PR56: Native Runtime bootstrap, selection and repair.
///
/// AOOS must be usable immediately after cloning the repository. The product
/// owns the Runtime lifecycle: on every startup a Runtime is selected with no
/// prompts, no dialogs and no setup wizard.
///
/// Startup rules:
///  1. If the user has selected a Runtime, load it.
///  2. Else if `AOOS/runtime/` exists, load it.
///  3. Else create the Native Runtime automatically.
///
/// After selection the Runtime is repaired: missing Runtime folders,
/// Department folders, Workspace folders, README, START_HERE and Reports are
/// recreated automatically. Startup never stops and the user is never asked.
class NativeRuntimeService {
  NativeRuntimeService._();

  static final NativeRuntimeService instance = NativeRuntimeService._();

  /// Top-level folders of every AOOS Runtime.
  static const List<String> runtimeFolders = [
    '00_Core',
    '01_Governance',
    '02_Objects',
    '03_Knowledge',
    '04_Workspace',
    '05_Interfaces',
    '06_Deployments',
    '98_Archive',
    '99_Lab',
  ];

  /// The Department folders auto-created by the Native Runtime.
  static const List<String> departments = [
    'Board',
    'Architecture',
    'Design',
    'Market',
    'Monitoring',
    'Organization',
    'Logistics',
    'Product',
  ];

  /// The workspace subfolders of every Department.
  static const List<String> departmentWorkspaceFolders = [
    '00_Inbox',
    '01_Working',
    '02_Review',
    '03_Completed',
  ];

  /// Runs the PR56 startup sequence and activates the selected Runtime.
  Future<void> bootstrap() async {
    await RuntimeSettingsService.instance.load();

    // 1. User-selected Runtime.
    final selected = RuntimeSettingsService.instance.runtimeRoot;
    if (selected != null && selected.isNotEmpty && Directory(selected).existsSync()) {
      await activate(selected);
      return;
    }

    // 2. Native Runtime already exists.
    final nativeRoot = NativeRuntimePaths.nativeRuntimeRoot;
    if (Directory(nativeRoot).existsSync()) {
      await activate(nativeRoot);
      return;
    }

    // 3. Create the Native Runtime.
    await createNativeRuntime();
    await activate(nativeRoot);
  }

  /// Activates [root] as the selected Runtime: repairs it, registers it in the
  /// RuntimeFolderService and persists the selection.
  Future<void> activate(String root) async {
    await repair(root);
    RuntimeFolderService.instance.selectRuntime(root);
    await RuntimeLoaderService.instance.load(root);
    await RuntimeSettingsService.instance.save(root);
  }

  /// Creates the full Native Runtime structure under the AOOS root.
  Future<void> createNativeRuntime() async {
    final root = NativeRuntimePaths.nativeRuntimeRoot;
    final dir = Directory(root);
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    await _ensureRuntimeStructure(root);
    await _ensureDepartments(root);
  }

  /// Repairs [root]: recreates any missing Runtime, Department or Workspace
  /// infrastructure. Existing content is never modified or overwritten.
  Future<void> repair(String root) async {
    final dir = Directory(root);
    if (!dir.existsSync()) await dir.create(recursive: true);
    await _ensureRuntimeStructure(root);

    // Department folders: on the Native Runtime the full standard set is
    // guaranteed; on an external Runtime each department that already exists
    // is repaired in place, and the Departments folder is created when missing.
    final departmentsDir = Directory('$root/${RuntimeFolderService.departmentsFolder}');
    final isNative = _samePath(root, NativeRuntimePaths.nativeRuntimeRoot);
    if (isNative || !departmentsDir.existsSync()) {
      await _ensureDepartments(root);
    } else {
      for (final dept in _existingDepartments(departmentsDir)) {
        await _ensureDepartment('${departmentsDir.path}/$dept');
      }
    }
  }

  /// True when [a] and [b] are the same path (after resolving `.`).
  ///
  /// Returns false when either path does not exist yet.
  bool _samePath(String a, String b) {
    if (!Directory(a).existsSync() || !Directory(b).existsSync()) return false;
    try {
      return Directory(a).resolveSymbolicLinksSync() ==
          Directory(b).resolveSymbolicLinksSync();
    } catch (e) {
      debugPrint('[NativeRuntime] _samePath failed: $e');
      return false;
    }
  }

  /// Creates the Runtime-level folders and boot files.
  Future<void> _ensureRuntimeStructure(String root) async {
    for (final folder in runtimeFolders) {
      await _ensureDirectory('$root/$folder');
    }

    await _ensureFile('$root/README.md', _rootReadme);
    await _ensureFile('$root/START_HERE.md', _startHere);
    await _ensureFile('$root/00_Core/Runtime_Structure.md', _runtimeStructure);
    await _ensureFile('$root/01_Governance/README.md', _governanceReadme);
    await _ensureFile('$root/01_Governance/02_Board/README.md', _boardReadme);
  }

  /// Creates every standard Department with its full workspace structure.
  Future<void> _ensureDepartments(String root) async {
    for (final dept in departments) {
      await _ensureDepartment('$root/${RuntimeFolderService.departmentsFolder}/$dept');
    }
  }

  /// Creates one Department's workspace folders and boot files.
  Future<void> _ensureDepartment(String path) async {
    await _ensureDirectory(path);
    await _ensureFile('$path/README.md', departmentReadme(path));
    await _ensureFile('$path/START_HERE.md', departmentStartHere(path));
    for (final folder in departmentWorkspaceFolders) {
      await _ensureDirectory('$path/$folder');
    }
    await _ensureDirectory('$path/Reports');
    await _ensureFile('$path/Reports/README.md', _reportsReadme);
  }

  /// Lists the department folder names that already exist in [departmentsDir].
  List<String> _existingDepartments(Directory departmentsDir) {
    final names = <String>[];
    try {
      for (final entity in departmentsDir.listSync(followLinks: false)) {
        if (!FileSystemEntity.isDirectorySync(entity.path)) continue;
        final name = entity.path.split(RegExp(r'[/\\]')).last;
        if (name.isNotEmpty) names.add(name);
      }
    } catch (e) {
      debugPrint('[NativeRuntime] Failed to list departments: $e');
    }
    return names;
  }

  Future<void> _ensureDirectory(String path) async {
    final dir = Directory(path);
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
  }

  Future<void> _ensureFile(String path, String content) async {
    final file = File(path);
    if (file.existsSync()) return;
    try {
      await file.parent.create(recursive: true);
      await file.writeAsString(content, flush: true);
    } catch (e) {
      debugPrint('[NativeRuntime] Failed to create $path: $e');
    }
  }

  static String _departmentName(String path) {
    final segments = path
        .split(RegExp(r'[/\\]'))
        .where((s) => s.isNotEmpty)
        .toList();
    return segments.isEmpty ? 'Department' : segments.last;
  }

  String departmentReadme(String path) {
    final name = _departmentName(path);
    return '# $name\n\n'
        'This is the $name Department workspace.\n\n'
        'Use this directory for all $name work and reports.\n';
  }

  String departmentStartHere(String path) {
    final name = _departmentName(path);
    return '# Welcome to the $name Department Workspace\n\n'
        'This document serves as the starting point for this Department.\n\n'
        '## Department Responsibilities\n\n'
        '- **Execute Missions**: Complete assigned work and deliver results\n'
        '- **Maintain Workspace**: Keep this workspace organized\n'
        '- **Report Progress**: Provide regular updates on mission status\n'
        '- **Store Reports**: Save completed work reports in the Reports folder\n\n'
        '## Workspace Structure\n\n'
        '- **00_Inbox**: Tasks and items that need attention\n'
        '- **01_Working**: Active work in progress\n'
        '- **02_Review**: Work awaiting review or approval\n'
        '- **03_Completed**: Completed items and final reports\n'
        '- **Reports**: All work reports produced by this Department\n';
  }
}

const String _rootReadme = '''
# AOOS Runtime

This is the built-in Native Runtime that ships with AOOS.

The Runtime is the single source of truth. All work reads from the Runtime
and every completed task is saved back to the Runtime as Markdown.

## Top-Level Folders

- 00_Core: Identity, Runtime charter, manifest, philosophy, onboarding
- 01_Governance: Governance chain — README, Board, Meetings, Dispositions
- 02_Objects: Runtime objects — Agent, Decision, Department, Project, Task
- 03_Knowledge: Shared knowledge — Concepts, Principles, Patterns, Lessons
- 04_Workspace: Working area — Departments, Projects, Reports
- 05_Interfaces: Interfaces and protocols — Agent, AI, Prompt, Git
- 06_Deployments: Deployment artifacts
- 98_Archive: Archived and historical content
- 99_Lab: Experiments and prototypes

## Departments

Departments live under `04_Workspace/Departments/`. Every Department has its
own workspace with README, START_HERE and a Reports folder.
''';

const String _startHere = '''
# START_HERE

歡迎加入 AOOS（AI Organization Operating System）。

本文件是所有 Agent、AI 員工與外部協作者進入 AOOS Runtime 的唯一入口。

開始任何工作前，請完整閱讀本文件。未完成本文件要求前，不得開始任何工作。

## AOOS Runtime

AOOS Runtime 是所有工作的唯一事實來源（Single Source of Truth）。

所有工作皆以 Runtime 目前存在的內容為準。

若 Runtime 與你的模型知識、經驗或推測不同，請永遠以 Runtime 為準。

不得：

- 推測 Runtime 結構、資料夾或檔名
- 建立不存在的資料夾或制度
- 修改 Runtime Framework 或 Governance
- 修改其他 Department

若資訊不足，請停止並回報董事會，不得自行補齊。

## Language

工作報告預設以繁體中文（Traditional Chinese）撰寫，除非董事會另有指示。
''';

const String _runtimeStructure = '''
# Runtime Structure

This file is the single source of truth for the AOOS Runtime folder structure.

## Top-Level Runtime Folders

00_Core
01_Governance
02_Objects
03_Knowledge
04_Workspace
05_Interfaces
06_Deployments
98_Archive
99_Lab

No other top-level folder may exist without amending this specification.

## Department Folders

04_Workspace/Departments/Board
04_Workspace/Departments/Architecture
04_Workspace/Departments/Design
04_Workspace/Departments/Market
04_Workspace/Departments/Monitoring
04_Workspace/Departments/Organization
04_Workspace/Departments/Logistics
04_Workspace/Departments/Product

Every Department contains README.md, START_HERE.md, 00_Inbox, 01_Working,
02_Review, 03_Completed and Reports.
''';

const String _governanceReadme = '''
# Governance

This is the Governance chain of the Runtime.

- 01_Organization: organizational structure
- 02_Board: Board of Directors workspace
- 03_Templates: reusable governance templates
- 04_Incubator: proposals under incubation

The Board governs decisions, dispatch, review and closure.
''';

const String _boardReadme = '''
# Board

The Board governs the Runtime.

- Reviews discussions and summarizes Board decisions (BOD)
- Dispatches Missions to Departments
- Reviews and closes completed work

Departments execute; the Board governs.
''';

const String _reportsReadme = '''
# Reports

All work reports produced by this Department should be saved here.

Reports should include:

- Mission completion status
- Results and outcomes
- Issues or blockers encountered
- Recommendations for future work
''';
