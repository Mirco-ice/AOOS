import 'dart:io';
import 'package:flutter/foundation.dart';
import 'runtime_folder_service.dart';
import 'runtime_metadata_service.dart';

/// Owns the Department Runtime Snapshot (`Current.md`) of every department.
///
/// The snapshot lives at `04_Workspace/Departments/<Department>/Current.md`
/// and is the single source of truth for the department's live state. The
/// Board reads it instead of scanning history; history folders remain
/// archives only.
///
/// `Current.md` follows the Runtime Object Metadata Standard: a metadata
/// block on top (ObjectType, Department, Status, Mission, LatestReport,
/// Updated) and free-form Notes below. After a successful report save only
/// the metadata is updated; the Notes body is preserved verbatim.
class DepartmentSnapshotService {
  static final DepartmentSnapshotService instance =
      DepartmentSnapshotService();

  /// The snapshot file name inside a Department folder.
  static const String fileName = 'Current.md';

  /// The absolute path of the snapshot for [department], or an empty string
  /// when no Runtime Root is selected or the department is empty.
  String pathFor(String department) {
    final root = RuntimeFolderService.instance.runtimeRoot;
    if (root == null || root.isEmpty || department.isEmpty) return '';
    return '$root/${RuntimeFolderService.departmentsFolder}'
        '/$department/$fileName';
  }

  /// Creates the snapshot for [department] when missing. Returns false when
  /// no Runtime Root is selected or the write fails.
  Future<bool> ensure(String department) async {
    final path = pathFor(department);
    if (path.isEmpty) return false;
    final file = File(path);
    if (file.existsSync()) return true;
    try {
      await file.writeAsString(_template(department), flush: true);
      return true;
    } catch (e) {
      debugPrint('[DepartmentSnapshot] Failed to create $path: $e');
      return false;
    }
  }

  /// Reads the current snapshot content for [department], or null when no
  /// Runtime Root is selected, the file is missing, or reading fails.
  String? read(String department) {
    final path = pathFor(department);
    if (path.isEmpty) return null;
    final file = File(path);
    if (!file.existsSync()) return null;
    try {
      return file.readAsStringSync();
    } catch (e) {
      debugPrint('[DepartmentSnapshot] Failed to read $path: $e');
      return null;
    }
  }

  /// Updates the snapshot metadata after a successful report save and creates
  /// the snapshot when missing. Only Status, Mission, LatestReport and Updated
  /// change; Current Focus and the Notes body are preserved verbatim.
  Future<bool> updateAfterSave({
    required String department,
    required String mission,
    required String status,
    required String latestReport,
    required String lastUpdated,
  }) async {
    final path = pathFor(department);
    if (path.isEmpty) return false;

    final file = File(path);
    if (!file.existsSync()) {
      final created = await ensure(department);
      if (!created) return false;
    }

    final content = read(department) ?? _template(department);
    final updated = RuntimeMetadataService.instance.update(content, {
      'Status': status,
      'Mission': mission,
      'LatestReport': latestReport,
      'Updated': lastUpdated,
    });

    try {
      await file.writeAsString(updated, flush: true);
      return true;
    } catch (e) {
      debugPrint('[DepartmentSnapshot] Failed to write $path: $e');
      return false;
    }
  }

  /// Formats [time] as `yyyy-mm-dd hh:mm`.
  static String timestamp(DateTime time) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${time.year}'
        '-${two(time.month)}'
        '-${two(time.day)} '
        '${two(time.hour)}'
        ':${two(time.minute)}';
  }

  /// The snapshot template: a metadata block plus a Notes section.
  String _template(String department) {
    return RuntimeMetadataService.instance.serialize({
      'ObjectType': 'Snapshot',
      'Department': department,
      'Status': 'Idle',
      'Mission': '',
      'LatestReport': '',
      'Updated': '',
    }, _notesTemplate);
  }

  /// Free-form Notes body kept below the metadata block.
  String get _notesTemplate => '## Notes\n\n...';
}
