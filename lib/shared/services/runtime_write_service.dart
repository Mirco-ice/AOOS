import 'dart:io';
import 'package:flutter/foundation.dart';
import '../models/mission.dart';
import 'department_router.dart';
import 'markdown_preview_service.dart';
import 'runtime_folder_service.dart';
import 'runtime_loader_service.dart';
import 'runtime_metadata_service.dart';
import 'work_report_builder.dart';

/// The ONE official Runtime write entry point (PR43).
///
/// Every write into the Runtime goes through this service:
///
///  - [writeReport] — Agent-produced conversation report
///    (`<dept>/Reports/PR-<timestamp>.md`), the same path the chat flow uses.
///  - [writeMissionReport] — Mission completion report.
///  - [writeWorkReport] — structured Work Report (PR40).
///  - [writeObject] — generic object / Board Decision.
///
/// A successful write refreshes the Runtime Index so the new document becomes
/// discoverable in the Explorer. The legacy `RuntimeWriter` is a deprecated
/// wrapper that delegates here for compatibility.
class RuntimeWriteService extends ChangeNotifier {
  RuntimeWriteService._() {
    RuntimeFolderService.instance.addListener(_onFolderChanged);
  }

  static final RuntimeWriteService instance = RuntimeWriteService._();

  bool _isWriting = false;
  String? _error;

  /// True while writing to the Runtime filesystem.
  bool get isWriting => _isWriting;

  /// The error message when a write fails.
  String? get error => _error;

  /// Computes the File that the next Agent report for [department] will be
  /// written to, without creating it.
  ///
  /// Both the conversation attachment and the write path use this so the
  /// report bubble always points at the exact file the save produces. Returns
  /// null when no Runtime Root is selected or the department is empty.
  File? prepareReportFile(String department) {
    final root = RuntimeFolderService.instance.runtimeRoot;
    if (root == null || root.isEmpty || department.isEmpty) return null;

    final workspace = DepartmentRouter().resolve(department);
    final base = workspace?.path ??
        '$root/${RuntimeFolderService.departmentsFolder}/$department';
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

  /// Saves an Agent-produced [markdown] report for [department].
  ///
  /// When [target] is provided the report is written to that exact file (the
  /// one already attached to the conversation); otherwise the next available
  /// timestamped filename is used. Creates the Reports folder automatically
  /// and never overwrites an existing file.
  ///
  /// The saved report is selected and previewed, so the Workbench reflects the
  /// Runtime immediately. Returns the report path relative to the Departments
  /// folder (e.g. `Product/Reports/PR-20260801-171530.md`), or null when no
  /// Runtime Root is selected or the write fails.
  Future<String?> writeReport({
    required String department,
    required String markdown,
    File? target,
  }) async {
    _isWriting = true;
    _error = null;
    notifyListeners();

    final file = target ?? prepareReportFile(department);
    if (file == null) {
      _error = 'No Runtime root selected';
      _isWriting = false;
      notifyListeners();
      return null;
    }

    final reportsDir = file.parent;
    if (!reportsDir.existsSync()) {
      try {
        await reportsDir.create(recursive: true);
      } catch (e) {
        _error = 'Failed to create $reportsDir: $e';
        debugPrint('[RuntimeWriteService] $_error');
        _isWriting = false;
        notifyListeners();
        return null;
      }
    }

    try {
      await file.writeAsString(markdown, flush: true);
    } catch (e) {
      _error = 'Failed to write $file: $e';
      debugPrint('[RuntimeWriteService] $_error');
      _isWriting = false;
      notifyListeners();
      return null;
    }

    // Auto-refresh: the saved report becomes the selected document and is
    // previewed immediately. No extra click is required.
    RuntimeFolderService.instance.selectFile(file);
    MarkdownPreviewService.instance.open(file);

    _isWriting = false;
    notifyListeners();

    final name = file.path.split(RegExp(r'[/\\]')).last;
    return '$department/Reports/$name';
  }

  /// Writes a Mission Report to the Department's Reports folder.
  ///
  /// The file is saved to:
  /// `<root>/04_Workspace/Departments/<department>/Reports/Mission-{id}-{timestamp}.md`
  ///
  /// Returns the full path of the created file on success, null on failure.
  Future<String?> writeMissionReport({
    required String missionId,
    required String reportContent,
    required String department,
    String reportTitle = 'Mission Report',
    String creator = 'Board',
    String workspace = 'board',
  }) async {
    _isWriting = true;
    _error = null;
    notifyListeners();

    final root = RuntimeFolderService.instance.rootPath;
    if (root == null || root.isEmpty) {
      _error = 'No Runtime root selected';
      _isWriting = false;
      notifyListeners();
      return null;
    }

    try {
      // Build the full path to the reports folder
      final reportsDir = Directory(
        '$root/${RuntimeFolderService.departmentsFolder}/$department/Reports',
      );

      // Ensure the reports directory exists
      if (!reportsDir.existsSync()) {
        await reportsDir.create(recursive: true);
      }

      // Generate filename: Mission-{id}-{timestamp}.md
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = '$reportTitle-$missionId-$timestamp.md';
      final filePath = '${reportsDir.path}/$fileName';

      // Create metadata for the Mission Report
      final metadata = <String, String>{
        'ObjectType': 'Report',
        'ID': 'R-${timestamp.toString().padLeft(12, '0')}',
        'Title': reportContent
            .split('\n')
            .where((line) => line.isNotEmpty && !line.startsWith('---'))
            .take(3)
            .join(' '),
        'Status': 'Review',
        'Department': department,
        'Creator': creator,
        'Workspace': workspace,
        'MissionID': missionId,
        'ReportID': 'R-${timestamp.toString().padLeft(12, '0')}',
        'Created': DateTime.now().toIso8601String(),
        'Updated': DateTime.now().toIso8601String(),
      };

      // Serialize with metadata block
      final document = RuntimeMetadataService.instance.serialize(
        metadata,
        reportContent,
      );

      // Write to disk
      final file = File(filePath);
      await file.writeAsString(document);

      debugPrint('[RuntimeWriteService] Written: $filePath');

      // Refresh the Runtime Index
      RuntimeLoaderService.instance.load(root);

      _isWriting = false;
      notifyListeners();

      return filePath;
    } catch (e) {
      _error = 'Failed to write Mission Report: $e';
      debugPrint('[RuntimeWriteService] Error writing Mission Report: $_error');
      _isWriting = false;
      notifyListeners();
      return null;
    }
  }

  /// Writes the structured Work Report (PR40) for a completed Mission.
  ///
  /// The Work Report is the AOOS organizational memory: a Markdown document
  /// with the Mission info, Summary, Modified Files, Validation, Known Issues,
  /// Next Recommendation and Handover sections. It is saved next to the
  /// Mission report in:
  /// `<root>/04_Workspace/Departments/<department>/Reports/`
  ///
  /// Returns the full path of the created file on success, null on failure.
  Future<String?> writeWorkReport({
    required Mission mission,
    required String reportContent,
    DateTime? completedAt,
  }) async {
    _isWriting = true;
    _error = null;
    notifyListeners();

    final root = RuntimeFolderService.instance.rootPath;
    if (root == null || root.isEmpty) {
      _error = 'No Runtime root selected';
      _isWriting = false;
      notifyListeners();
      return null;
    }

    try {
      final reportsDir = Directory(
        '$root/${RuntimeFolderService.departmentsFolder}/${mission.department}/Reports',
      );
      if (!reportsDir.existsSync()) {
        await reportsDir.create(recursive: true);
      }

      final at = completedAt ?? DateTime.now();
      final timestamp = at.millisecondsSinceEpoch;
      final fileName = 'WorkReport-${mission.id}-$timestamp.md';
      final filePath = '${reportsDir.path}/$fileName';

      final body = WorkReportBuilder().build(
        mission: mission,
        reportContent: reportContent,
        completedAt: at,
      );

      final metadata = <String, String>{
        'ObjectType': 'Report',
        'ID': 'WR-${timestamp.toString().padLeft(12, '0')}',
        'Title': 'Work Report - ${mission.id}',
        'Status': 'Completed',
        'Department': mission.department,
        'Creator': mission.creator,
        'Workspace': mission.workspace,
        'MissionID': mission.id,
        'ReportID': 'WR-${timestamp.toString().padLeft(12, '0')}',
        'Created': at.toIso8601String(),
        'Updated': at.toIso8601String(),
      };
      final document = RuntimeMetadataService.instance.serialize(
        metadata,
        body,
      );

      final file = File(filePath);
      await file.writeAsString(document);

      debugPrint('[RuntimeWriteService] Work Report written: $filePath');

      // Refresh the Runtime Index so the Work Report becomes discoverable
      // and re-openable in the Runtime Explorer.
      RuntimeLoaderService.instance.load(root);

      _isWriting = false;
      notifyListeners();

      return filePath;
    } catch (e) {
      _error = 'Failed to write Work Report: $e';
      debugPrint('[RuntimeWriteService] Error writing Work Report: $_error');
      _isWriting = false;
      notifyListeners();
      return null;
    }
  }

  /// Writes a generic object to the Runtime.
  ///
  /// The file is saved to:
  /// `<root>/04_Workspace/<objectType>/<id>.md`
  ///
  /// Returns the full path of the created file on success, null on failure.
  Future<String?> writeObject({
    required String objectType,
    required String id,
    required String content,
    String title = '',
    String? department,
    String creator = 'System',
    String workspace = 'board',
  }) async {
    _isWriting = true;
    _error = null;
    notifyListeners();

    final root = RuntimeFolderService.instance.rootPath;
    if (root == null || root.isEmpty) {
      _error = 'No Runtime root selected';
      _isWriting = false;
      notifyListeners();
      return null;
    }

    try {
      // Determine the target folder based on objectType
      String targetFolder;
      if (objectType == 'Report') {
        targetFolder =
            '$root/${RuntimeFolderService.departmentsFolder}/$department/Reports';
      } else if (objectType == 'Board Decision') {
        targetFolder = '$root/${RuntimeFolderService.governanceFolder}/'
            '${RuntimeFolderService.boardFolder}';
      } else {
        targetFolder = '$root/02_Objects';
      }

      // Ensure the target directory exists
      final targetDir = Directory(targetFolder);
      if (!targetDir.existsSync()) {
        await targetDir.create(recursive: true);
      }

      // Generate filename: <id>.md
      final filePath = '${targetDir.path}/$id.md';

      // Create metadata
      final metadata = <String, String>{
        'ObjectType': objectType,
        'ID': id,
        'Title': title.isNotEmpty ? title : id,
        'Status': 'Created',
        'Department': ?department,
        'Creator': creator,
        'Workspace': workspace,
        'Created': DateTime.now().toIso8601String(),
        'Updated': DateTime.now().toIso8601String(),
      };

      // Serialize with metadata block
      final document = RuntimeMetadataService.instance.serialize(
        metadata,
        content,
      );

      // Write to disk
      final file = File(filePath);
      await file.writeAsString(document);

      debugPrint('[RuntimeWriteService] Written: $filePath');

      // Refresh the Runtime Index
      RuntimeLoaderService.instance.load(root);

      _isWriting = false;
      notifyListeners();

      return filePath;
    } catch (e) {
      _error = 'Failed to write object: $e';
      debugPrint('[RuntimeWriteService] Error writing object: $_error');
      _isWriting = false;
      notifyListeners();
      return null;
    }
  }

  /// Clears the error state.
  void clearError() {
    if (_error != null || _isWriting) {
      _error = null;
      notifyListeners();
    }
  }

  /// Called whenever the selected Runtime folder changes.
  void _onFolderChanged() {
    if (RuntimeFolderService.instance.rootPath == null) {
      _error = 'No Runtime folder selected';
      _isWriting = false;
      notifyListeners();
    }
  }

  /// Returns a `YYYYMMDD-HHMMSS` timestamp for Agent report filenames.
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