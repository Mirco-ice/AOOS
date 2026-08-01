import 'dart:io';
import 'package:flutter/foundation.dart';
import 'department_snapshot_service.dart';
import 'runtime_folder_service.dart';
import 'runtime_metadata_service.dart';

/// Boots the Board Runtime Context straight from the filesystem.
///
/// The Board reads the Runtime before every discussion. Boot chain:
/// `START_HERE.md` → `01_Governance` → `02_Board` →
/// `04_Workspace/Departments`. Every department contributes its `README.md`
/// and its `Current.md` snapshot only.
///
/// History is never read: the Board never scans `01_Working`, `02_Review`,
/// `03_Completed` or `Reports`. `Current.md` is the single source of truth
/// for a department's live state.
///
/// Read-only and never guesses: only files that exist are read, missing files
/// and folders are skipped, and the Runtime is never scanned as a whole.
class BoardRuntimeLoader {
  /// Builds the single Board Runtime Context from the selected Runtime root.
  ///
  /// Returns an empty string when no Runtime Root is selected or no readable
  /// Markdown exists.
  String build() {
    final root = RuntimeFolderService.instance.runtimeRoot;
    if (root == null || root.isEmpty) return '';

    final parts = <String>[
      _readIfExists('$root/START_HERE.md', 'START_HERE'),
      _readIfExists('$root/01_Governance/README.md', '01_Governance'),
      _readIfExists(
        '$root/01_Governance/02_Board/README.md',
        '02_Board',
      ),
    ];

    final departments = _buildDepartments(root);
    if (departments.isNotEmpty) {
      parts.add(
        '${_header('04_Workspace/Departments')}\n'
        '${departments.join('\n\n----------------\n\n')}',
      );
    }

    return parts.where((p) => p.trim().isNotEmpty).join('\n\n');
  }

  /// Builds the department section of the context. Each department contributes
  /// only its `README.md` and `Current.md`; departments without any readable
  /// Markdown are skipped.
  List<String> _buildDepartments(String root) {
    final departmentsDir = '$root/04_Workspace/Departments';
    final names = RuntimeFolderService.instance.departments;
    final sections = <String>[];

    for (final name in names) {
      final departmentDir = Directory('$departmentsDir/$name');
      if (!departmentDir.existsSync()) continue;

      final blocks = <String>[];
      final readme = _readIfExists('${departmentDir.path}/README.md', 'README');
      if (readme.isNotEmpty) blocks.add(readme);
      final current = _readSnapshot(name);
      if (current.isNotEmpty) blocks.add(current);

      if (blocks.isEmpty) continue;
      sections.add('${_header(name)}\n${blocks.join('\n\n')}');
    }

    return sections;
  }

  /// Reads the department snapshot metadata directly and its Notes body.
  ///
  /// Metadata is never summarized: Status, Mission, LatestReport and
  /// Department are output straight from the metadata block. Only the Notes
  /// body stays as Markdown.
  String _readSnapshot(String department) {
    final content = DepartmentSnapshotService.instance.read(department);
    if (content == null || content.trim().isEmpty) return '';

    final doc = RuntimeMetadataService.instance.parse(content);
    final parts = <String>[_header('Current')];
    if (doc.metadata.isNotEmpty) {
      parts.add(
        doc.metadata.entries
            .map((e) => '${e.key}: ${e.value}')
            .join('\n'),
      );
    }
    if (doc.body.trim().isNotEmpty) {
      parts.add('${_header('Notes')}\n${doc.body.trim()}');
    }
    return parts.join('\n\n');
  }

  /// Reads [path] as a labeled section, or returns an empty string when the
  /// file is missing or unreadable.
  String _readIfExists(String path, String label) {
    final file = File(path);
    if (!file.existsSync()) return '';
    final content = _readSafe(file);
    if (content.trim().isEmpty) return '';
    return '${_header(label)}\n$content';
  }

  /// Reads the file content, returning an empty string on failure.
  String _readSafe(File file) {
    try {
      return file.readAsStringSync();
    } catch (e) {
      debugPrint('[BoardRuntimeLoader] Error reading ${file.path}: $e');
      return '';
    }
  }

  /// A Markdown section header with an underline.
  static String _header(String title) => '$title\n${'-' * title.length}';
}
