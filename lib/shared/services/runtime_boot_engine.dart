import 'dart:io';
import 'package:flutter/foundation.dart';
import 'department_router.dart';
import 'runtime_folder_service.dart';

/// The boot plan derived from START_HERE.md.
class BootPlan {
  /// All documents that are part of the Runtime boot.
  final List<String> bootDocuments;

  /// The ordered sequence of documents to load.
  final List<String> bootOrder;

  /// The Department workspace Markdown files discovered under the numbered
  /// subfolders `00_Incoming`, `01_Working`, `02_Review` and `03_Completed`,
  /// in boot order. Only first-level files are collected, never recursively.
  final List<String> workspaceDocuments;

  final String language;
  final String authority;
  final String runtimeVersion;

  const BootPlan({
    required this.bootDocuments,
    required this.bootOrder,
    this.workspaceDocuments = const [],
    this.language = '',
    this.authority = '',
    this.runtimeVersion = '',
  });

  /// True when the plan contains no documents to load.
  bool get isEmpty => bootOrder.isEmpty;
}

/// Determines the Runtime boot sequence from START_HERE.md.
///
/// No boot rules are hard-coded here. The engine reads START_HERE.md at the
/// Runtime Root and parses the boot order, language, authority and runtime
/// version from it. Only the entry file name and the Department workspace
/// resolution are known to the engine; the workspace documents are discovered
/// by scanning the Department's numbered subfolders (`00_Incoming`,
/// `01_Working`, `02_Review`, `03_Completed`) at first level.
class RuntimeBootEngine {
  static const String startFile = 'START_HERE.md';

  /// Builds the [BootPlan] for [department].
  ///
  /// Reports every real parsing step through [onStep].
  /// Returns an empty plan when no Runtime Root is selected or START_HERE.md
  /// is missing/unreadable.
  Future<BootPlan> build({
    required String department,
    void Function(String step)? onStep,
  }) async {
    final root = RuntimeFolderService.instance.runtimeRoot;
    if (root == null || root.isEmpty) {
      onStep?.call('No Runtime Root');
      return const BootPlan(bootDocuments: [], bootOrder: []);
    }

    final file = File('$root/$startFile');
    onStep?.call('Reading $startFile');
    var content = '';
    if (file.existsSync()) {
      try {
        content = await file.readAsString();
      } catch (e) {
        debugPrint('[RuntimeBootEngine] Error reading $startFile: $e');
      }
    } else {
      debugPrint('[RuntimeBootEngine] $startFile not found in $root');
    }

    final docs = <String>[];
    for (final doc in _parseBootDocuments(content)) {
      if (!docs.contains(doc)) docs.add(doc);
    }
    final order = List<String>.of(docs);

    // The selected Department workspace is part of the boot plan: its README
    // plus every first-level Markdown file discovered under its numbered
    // subfolders `00_Incoming`, `01_Working`, `02_Review`, `03_Completed`.
    final workspaceDocuments = <String>[];
    onStep?.call('Resolving Department: $department');
    final workspace = DepartmentRouter().resolve(department);
    if (workspace != null) {
      final readme = '${workspace.path}/README.md';
      if (!order.contains(readme)) {
        order.add(readme);
        docs.add(readme);
      }
      workspaceDocuments
          .addAll(_collectWorkspaceMarkdown(workspace.path, onStep));
      for (final doc in workspaceDocuments) {
        if (!order.contains(doc)) {
          order.add(doc);
          docs.add(doc);
        }
      }
    }

    return BootPlan(
      bootDocuments: docs,
      bootOrder: order,
      workspaceDocuments: workspaceDocuments,
      language: _parseMetadata(content, 'language'),
      authority: _parseMetadata(content, 'authority'),
      runtimeVersion: _parseMetadata(content, 'runtimeVersion'),
    );
  }

  /// The numbered Department workspace subfolders, in boot order.
  static const List<String> workspaceFolders = [
    '00_Incoming',
    '01_Working',
    '02_Review',
    '03_Completed',
  ];

  /// Collects every first-level Markdown file under the Department's numbered
  /// subfolders, in boot order. Missing subfolders are skipped (reported
  /// through [onStep]); recursion is never used. No filenames are hard-coded:
  /// the files are discovered from the real folders.
  static List<String> _collectWorkspaceMarkdown(
    String departmentPath,
    void Function(String step)? onStep,
  ) {
    final files = <String>[];
    for (final folder in workspaceFolders) {
      final dir = Directory('$departmentPath/$folder');
      if (!dir.existsSync()) {
        onStep?.call('Skipping $folder');
        continue;
      }
      try {
        for (final entity in dir.listSync(followLinks: false)) {
          if (entity is! File) continue;
          final name = entity.path.split(RegExp(r'[/\\]')).last;
          if (!name.toLowerCase().endsWith('.md')) continue;
          files.add(entity.path);
        }
      } catch (e) {
        debugPrint('[RuntimeBootEngine] Error listing $folder: $e');
      }
    }
    return files;
  }

  /// Parses boot documents from START_HERE.md.
  ///
  /// Supported list items:
  /// - `- path.md` / `* path.md` / `+ path.md`
  /// - `1. path.md`
  /// - `[label](path.md)`
  static List<String> _parseBootDocuments(String content) {
    final docs = <String>[];
    final listItem = RegExp(r'^\s*(?:[-*+]\s+|\d+[.)]\s+)');
    for (final raw in content.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty || !listItem.hasMatch(line)) continue;

      final link = RegExp(r'\]\(([^)]+\.md)\)').firstMatch(line);
      if (link != null) {
        final path = link.group(1)!.trim();
        if (path.isNotEmpty) docs.add(path);
        continue;
      }

      final plain = RegExp(r'(\S+\.md)\s*$').firstMatch(line);
      if (plain != null) {
        docs.add(plain.group(1)!);
      }
    }
    return docs;
  }

  /// Parses a `key: value` metadata line (e.g. `language: English`).
  static String _parseMetadata(String content, String key) {
    for (final raw in content.split('\n')) {
      final line = raw.trim();
      final idx = line.indexOf(':');
      if (idx <= 0) continue;
      final k = line.substring(0, idx).trim().toLowerCase();
      if (k == key.toLowerCase()) {
        return line.substring(idx + 1).trim();
      }
    }
    return '';
  }
}
