import 'dart:io';
import 'package:flutter/foundation.dart';
import 'department_router.dart';
import 'markdown_preview_service.dart';
import 'runtime_folder_service.dart';

/// Writes Agent-produced Markdown reports back into the Runtime.
///
/// Runtime is the source of truth: reports are saved under
/// `04_Workspace/Departments/<department>/Reports/` with a timestamped
/// filename. After a successful save the report is automatically selected in
/// the Runtime Explorer and previewed, so the Workbench always reflects the
/// Runtime without any manual action.
class RuntimeWriter {
  /// Computes the File that the next report for [department] will be written
  /// to, without creating it.
  ///
  /// Both the conversation attachment and the write path use this so the
  /// report bubble always points at the exact file the save produces. Returns
  /// null when no Runtime Root is selected or the department is empty.
  File? prepareReportFile(String department) {
    final root = RuntimeFolderService.instance.runtimeRoot;
    if (root == null || root.isEmpty || department.isEmpty) return null;

    final workspace = DepartmentRouter().resolve(department);
    final base = workspace?.path ??
        '$root/${DepartmentRouter.departmentsFolder}/$department';
    final reportsDir = Directory('$base/Reports');

    final timestamp = _timestamp(DateTime.now());
    var fileName = 'PR-$timestamp.md';
    var counter = 1;
    while (File('${reportsDir.path}/$fileName').existsSync()) {
      counter++;
      fileName = 'PR-$timestamp-$counter.md';
    }
    return File('${reportsDir.path}/$fileName');
  }

  /// Saves [markdown] as a new timestamped report for [department].
  ///
  /// When [target] is provided the report is written to that exact file
  /// (the one already attached to the conversation); otherwise the next
  /// available timestamped filename is used.
  ///
  /// Creates the Reports folder automatically when missing.
  /// Never overwrites an existing file.
  ///
  /// Returns the report path relative to the Departments folder
  /// (e.g. `Product/Reports/PR-20260801-171530.md`), or null when no Runtime
  /// Root is selected or the write fails.
  Future<String?> write({
    required String department,
    required String markdown,
    File? target,
  }) async {
    final file = target ?? prepareReportFile(department);
    if (file == null) return null;

    final reportsDir = file.parent;
    if (!reportsDir.existsSync()) {
      try {
        reportsDir.createSync(recursive: true);
      } catch (e) {
        debugPrint('[RuntimeWriter] Failed to create $reportsDir: $e');
        return null;
      }
    }

    try {
      await file.writeAsString(markdown, flush: true);
    } catch (e) {
      debugPrint('[RuntimeWriter] Failed to write $file: $e');
      return null;
    }

    // Auto-refresh: the saved report becomes the selected document and is
    // previewed immediately. No extra click is required.
    RuntimeFolderService.instance.selectFile(file);
    MarkdownPreviewService.instance.open(file);

    final name = file.path.split(RegExp(r'[/\\]')).last;
    return '$department/Reports/$name';
  }

  /// Returns a `YYYYMMDD-HHMMSS` timestamp.
  static String _timestamp(DateTime now) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${now.year}'
        '${two(now.month)}'
        '${two(now.day)}-'
        '${two(now.hour)}'
        '${two(now.minute)}'
        '${two(now.second)}';
  }
}
