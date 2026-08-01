import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'runtime_boot_engine.dart';
import 'runtime_folder_service.dart';

/// The status of a single Runtime boot log entry.
enum BootLogStatus {
  loading,
  loaded,
  missing,

  /// Marks the start of the Department Workspace boot phase.
  workspace,

  /// Summarizes the Department Workspace boot phase.
  workspaceDone,
  complete,
}

/// A single entry in the Runtime boot log.
///
/// Every entry corresponds to a real event observed while executing the
/// BootPlan. Nothing is faked.
class BootLogEntry {
  final BootLogStatus status;

  /// The document path this entry refers to.
  /// Empty for [BootLogStatus.complete].
  final String document;

  /// Number of documents successfully loaded.
  /// Only meaningful for [BootLogStatus.complete].
  final int loadedCount;

  const BootLogEntry({
    required this.status,
    this.document = '',
    this.loadedCount = 0,
  });
}

/// The Runtime session produced by a boot.
class RuntimeSession {
  final String rootPath;
  final String startContent;
  final String department;
  final String workspace;
  final String departmentContent;

  /// Combined content of every loaded Workspace Markdown file.
  final String workspaceContent;

  /// The Workspace files successfully loaded, in order.
  final List<String> workspaceFiles;

  /// All documents loaded during the boot, in order.
  final List<String> bootDocuments;

  /// Total number of documents successfully loaded during boot.
  final int loadedDocuments;

  /// Total number of bytes read during boot.
  final int loadedBytes;

  /// Number of boot documents that were missing or failed to read.
  final int skippedDocuments;

  /// True when the workspace context limit (20 files / 300 KB) was reached
  /// and the loader stopped before loading the rest of the workspace.
  final bool contextLimitReached;

  /// The workspace this boot ran under (board or department).
  final WorkspaceMode workspaceMode;

  /// The Agent identity for this boot: `AOOS Board` for the Board,
  /// `AOOS <Department>` for a Department workspace.
  final String agentIdentity;

  const RuntimeSession({
    required this.rootPath,
    this.startContent = '',
    this.department = '',
    this.workspace = '',
    this.departmentContent = '',
    this.workspaceContent = '',
    this.workspaceFiles = const [],
    this.bootDocuments = const [],
    this.loadedDocuments = 0,
    this.loadedBytes = 0,
    this.skippedDocuments = 0,
    this.contextLimitReached = false,
    this.workspaceMode = WorkspaceMode.department,
    this.agentIdentity = '',
  });

  /// True when a Department workspace was resolved and loaded.
  bool get hasDepartment => workspace.isNotEmpty;

  /// Combined context text in Runtime order.
  ///
  /// Board boot: identity → START_HERE → Governance → Board.
  /// Department boot: identity → START_HERE → Department → Workspace.
  String get contextText {
    final parts = <String>[
      if (agentIdentity.trim().isNotEmpty) agentIdentity.trim(),
      if (startContent.trim().isNotEmpty) startContent.trim(),
      if (workspaceMode == WorkspaceMode.board) ...[
        if (departmentContent.trim().isNotEmpty)
          'Governance\n----------\n${departmentContent.trim()}',
        if (workspaceContent.trim().isNotEmpty)
          'Board\n---------\n${workspaceContent.trim()}',
      ] else ...[
        if (hasDepartment && departmentContent.trim().isNotEmpty)
          'Department: $department\n\n${departmentContent.trim()}',
        if (workspaceContent.trim().isNotEmpty)
          'Workspace\n---------\n${workspaceContent.trim()}',
      ],
    ];
    return parts.join('\n\n');
  }
}

/// Executes a [BootPlan] produced by the [RuntimeBootEngine].
///
/// The loader does NOT decide which files to read. It only executes the
/// boot order given by the plan. No boot rules are duplicated here.
class RuntimeLoader {
  static const String startFile = RuntimeBootEngine.startFile;

  /// Maximum number of workspace files loaded into context.
  static const int maxWorkspaceFiles = 20;

  /// Maximum size of the workspace context, in bytes (300 KB).
  static const int maxWorkspaceBytes = 300 * 1024;

  /// Loads the Runtime session by executing the BootPlan for [department].
  ///
  /// Reports every real boot step through [onStep] and every real document
  /// event through [onLog].
  Future<RuntimeSession> load({
    required String department,
    void Function(String step)? onStep,
    void Function(BootLogEntry entry)? onLog,
  }) async {
    final root = RuntimeFolderService.instance.runtimeRoot;
    if (root == null || root.isEmpty) {
      onStep?.call('No Runtime Root');
      return const RuntimeSession(rootPath: '');
    }

    // START_HERE.md is read by the engine to build the boot plan.
    final startHerePath = '$root/${RuntimeBootEngine.startFile}';
    onLog?.call(BootLogEntry(
      status: BootLogStatus.loading,
      document: startHerePath,
    ));
    onStep?.call('Loading $startHerePath');

    // Board workspace: boot the governance chain (START_HERE → Governance →
    // Board → Board.md → Meeting → Disposition). No Department is read.
    if (RuntimeFolderService.instance.workspaceMode == WorkspaceMode.board) {
      return _loadBoard(
        root: root,
        startHerePath: startHerePath,
        onStep: onStep,
        onLog: onLog,
      );
    }

    final plan = await RuntimeBootEngine().build(
      department: department,
      onStep: onStep,
    );
    if (plan.isEmpty) {
      onLog?.call(BootLogEntry(
        status: BootLogStatus.missing,
        document: startHerePath,
      ));
      onStep?.call('Boot plan is empty');
      onLog?.call(const BootLogEntry(
        status: BootLogStatus.complete,
        loadedCount: 0,
      ));
      return RuntimeSession(rootPath: root, department: department);
    }
    onLog?.call(BootLogEntry(
      status: BootLogStatus.loaded,
      document: startHerePath,
    ));

    String startContent = '';
    String departmentContent = '';
    final workspaceContents = <String>[];
    final workspaceFiles = <String>[];
    final loaded = <String>[startHerePath];
    String? workspace;
    final workspaceDocSet = plan.workspaceDocuments.toSet();
    var workspacePhaseStarted = false;
    var skippedDocuments = 0;
    var loadedBytes = 0;
    var workspaceBytes = 0;
    var contextLimitReached = false;

    for (final doc in plan.bootOrder) {
      final isExternal = _isAbsolutePath(doc);
      final path = isExternal ? doc : _resolve(root, doc);
      final isWorkspaceDoc = workspaceDocSet.contains(path);
      if (isWorkspaceDoc && !workspacePhaseStarted) {
        workspacePhaseStarted = true;
        onLog?.call(const BootLogEntry(status: BootLogStatus.workspace));
        onStep?.call('Loading Workspace...');
      }
      onLog?.call(BootLogEntry(
        status: BootLogStatus.loading,
        document: path,
      ));
      onStep?.call('Loading $path');
      final file = File(path);
      if (!file.existsSync()) {
        debugPrint('[RuntimeLoader] Not found: $path');
        onLog?.call(BootLogEntry(
          status: BootLogStatus.missing,
          document: path,
        ));
        onStep?.call('Skipping $path');
        skippedDocuments++;
        continue;
      }
      try {
        final content = await file.readAsString();
        onLog?.call(BootLogEntry(
          status: BootLogStatus.loaded,
          document: path,
        ));
        loaded.add(path);
        loadedBytes += utf8.encode(content).length;
        if (startContent.isEmpty) {
          startContent = content;
        }
        if (isWorkspaceDoc) {
          workspaceContents.add(content);
          workspaceFiles.add(path);
          workspaceBytes += utf8.encode(content).length;
          // Context limits: stop loading workspace files once 20 files or
          // 300 KB of workspace context is reached, whichever comes first.
          if (workspaceFiles.length >= maxWorkspaceFiles ||
              workspaceBytes >= maxWorkspaceBytes) {
            contextLimitReached = true;
            onStep?.call('Context limit reached.');
            break;
          }
        }
        // The Department README is the absolute-path document added by the
        // engine; START_HERE lists root-relative documents.
        if (isExternal && !isWorkspaceDoc && path.endsWith('README.md')) {
          workspace = Directory(path).parent.path;
          departmentContent = content;
        }
      } catch (e) {
        debugPrint('[RuntimeLoader] Error reading $path: $e');
        onLog?.call(BootLogEntry(
          status: BootLogStatus.missing,
          document: path,
        ));
        onStep?.call('Skipping $path');
        skippedDocuments++;
      }
    }

    if (workspace != null) {
      onLog?.call(BootLogEntry(
        status: BootLogStatus.workspaceDone,
        loadedCount: workspaceFiles.length,
      ));
      onStep?.call('Loaded ${workspaceFiles.length} workspace files.');
    }

    onStep?.call('Boot completed');
    onLog?.call(BootLogEntry(
      status: BootLogStatus.complete,
      loadedCount: loaded.length,
    ));
    return RuntimeSession(
      rootPath: root,
      startContent: startContent,
      department: department,
      workspace: workspace ?? '',
      departmentContent: departmentContent,
      workspaceContent: workspaceContents.join('\n\n'),
      workspaceFiles: workspaceFiles,
      bootDocuments: loaded,
      loadedDocuments: loaded.length,
      loadedBytes: loadedBytes,
      skippedDocuments: skippedDocuments,
      contextLimitReached: contextLimitReached,
      workspaceMode: WorkspaceMode.department,
      agentIdentity: 'AOOS $department',
    );
  }

  /// Loads the Board workspace boot.
  ///
  /// Order: START_HERE → `01_Governance/README` → `01_Governance/02_Board/
  /// README` → `Board.md` → `Meeting` → `Disposition`. Governance context is
  /// never merged with a Department; the Board governs on its own.
  Future<RuntimeSession> _loadBoard({
    required String root,
    required String startHerePath,
    void Function(String step)? onStep,
    void Function(BootLogEntry entry)? onLog,
  }) async {
    final governanceReadme = '$root/${RuntimeFolderService.governanceFolder}/'
        'README.md';
    final boardDir = '$root/${RuntimeFolderService.governanceFolder}/'
        '${RuntimeFolderService.boardFolder}';
    final boardReadme = '$boardDir/README.md';
    final boardDocs = _resolveBoardDocs(boardDir);

    String startContent = '';
    String governanceContent = '';
    final boardContents = <String>[];
    final boardFiles = <String>[];
    final loaded = <String>[];
    var skippedDocuments = 0;
    var loadedBytes = 0;
    var boardBytes = 0;
    var contextLimitReached = false;

    Future<void> readDoc(String path, {required bool isGovernance}) async {
      onLog?.call(BootLogEntry(
        status: BootLogStatus.loading,
        document: path,
      ));
      onStep?.call('Loading $path');
      final file = File(path);
      if (!file.existsSync()) {
        debugPrint('[RuntimeLoader] Not found: $path');
        onLog?.call(BootLogEntry(
          status: BootLogStatus.missing,
          document: path,
        ));
        onStep?.call('Skipping $path');
        skippedDocuments++;
        return;
      }
      try {
        final content = await file.readAsString();
        onLog?.call(BootLogEntry(
          status: BootLogStatus.loaded,
          document: path,
        ));
        loaded.add(path);
        loadedBytes += utf8.encode(content).length;
        if (isGovernance) {
          governanceContent = content;
        } else {
          boardContents.add(content);
          boardFiles.add(path);
          boardBytes += utf8.encode(content).length;
          if (boardFiles.length >= maxWorkspaceFiles ||
              boardBytes >= maxWorkspaceBytes) {
            contextLimitReached = true;
            onStep?.call('Context limit reached.');
          }
        }
      } catch (e) {
        debugPrint('[RuntimeLoader] Error reading $path: $e');
        onLog?.call(BootLogEntry(
          status: BootLogStatus.missing,
          document: path,
        ));
        onStep?.call('Skipping $path');
        skippedDocuments++;
      }
    }

    // START_HERE first.
    final startFile = File(startHerePath);
    if (!startFile.existsSync()) {
      onLog?.call(BootLogEntry(
        status: BootLogStatus.missing,
        document: startHerePath,
      ));
      onStep?.call('Skipping $startHerePath');
      skippedDocuments++;
    } else {
      try {
        startContent = await startFile.readAsString();
        onLog?.call(BootLogEntry(
          status: BootLogStatus.loaded,
          document: startHerePath,
        ));
        loaded.add(startHerePath);
        loadedBytes += utf8.encode(startContent).length;
      } catch (e) {
        debugPrint('[RuntimeLoader] Error reading $startHerePath: $e');
        onLog?.call(BootLogEntry(
          status: BootLogStatus.missing,
          document: startHerePath,
        ));
        onStep?.call('Skipping $startHerePath');
        skippedDocuments++;
      }
    }

    // Governance README, then the Board chain (README → Board.md → Meeting →
    // Disposition), all under the Board workspace.
    await readDoc(governanceReadme, isGovernance: true);
    for (final doc in [boardReadme, ...boardDocs]) {
      await readDoc(doc, isGovernance: false);
      if (contextLimitReached) break;
    }

    if (boardFiles.isNotEmpty) {
      onLog?.call(BootLogEntry(
        status: BootLogStatus.workspaceDone,
        loadedCount: boardFiles.length,
      ));
      onStep?.call('Loaded ${boardFiles.length} workspace files.');
    }

    onStep?.call('Boot completed');
    onLog?.call(BootLogEntry(
      status: BootLogStatus.complete,
      loadedCount: loaded.length,
    ));
    return RuntimeSession(
      rootPath: root,
      startContent: startContent,
      department: 'Board',
      workspace: boardDir,
      departmentContent: governanceContent,
      workspaceContent: boardContents.join('\n\n'),
      workspaceFiles: boardFiles,
      bootDocuments: loaded,
      loadedDocuments: loaded.length,
      loadedBytes: loadedBytes,
      skippedDocuments: skippedDocuments,
      contextLimitReached: contextLimitReached,
      workspaceMode: WorkspaceMode.board,
      agentIdentity: 'AOOS Board',
    );
  }

  /// Resolves the Board content chain: `Board.md`, then `Meeting` and
  /// `Disposition` (each either a first-level Markdown folder or a single
  /// `<name>.md` file).
  List<String> _resolveBoardDocs(String boardDir) {
    final docs = <String>[];
    final boardMd = File('$boardDir/Board.md');
    if (boardMd.existsSync()) docs.add(boardMd.path);
    docs.addAll(_folderOrFileMarkdown('$boardDir/Meeting'));
    docs.addAll(_folderOrFileMarkdown('$boardDir/Disposition'));
    return docs;
  }

  /// Returns first-level Markdown files of [path] when it is a folder, or the
  /// single `<path>.md` file when [path] is not a folder.
  List<String> _folderOrFileMarkdown(String path) {
    if (Directory(path).existsSync()) {
      return _listFirstLevelMarkdown(path);
    }
    final file = File('$path.md');
    if (file.existsSync()) return [file.path];
    return const [];
  }

  /// Lists first-level Markdown files under [dirPath], sorted by path.
  List<String> _listFirstLevelMarkdown(String dirPath) {
    final dir = Directory(dirPath);
    if (!dir.existsSync()) return const [];
    final files = <String>[];
    try {
      for (final entity in dir.listSync(followLinks: false)) {
        if (entity is! File) continue;
        final name = entity.path.split(RegExp(r'[/\\]')).last;
        if (!name.toLowerCase().endsWith('.md')) continue;
        files.add(entity.path);
      }
    } catch (e) {
      debugPrint('[RuntimeLoader] Error listing $dirPath: $e');
    }
    files.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return files;
  }

  /// Resolves a plan document path against the Runtime Root.
  String _resolve(String root, String doc) {
    if (_isAbsolutePath(doc)) return doc;
    return '$root/$doc';
  }

  static bool _isAbsolutePath(String doc) {
    return doc.startsWith('/') || RegExp(r'^[A-Za-z]:[\\/]').hasMatch(doc);
  }
}
