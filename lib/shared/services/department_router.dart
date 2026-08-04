import 'dart:io';
import 'package:flutter/foundation.dart';
import 'runtime_folder_service.dart';
import 'runtime_loader_service.dart';

/// The resolved workspace folder of a Department inside the Runtime.
class DepartmentWorkspace {
  final String department;
  final String path;

  const DepartmentWorkspace({required this.department, required this.path});
}

/// Maps a Department name to its workspace inside the Runtime.
///
/// Departments live under `04_Workspace/Departments/<Department>`.
/// Only the selected Department is resolved; no folder scanning.
class DepartmentRouter extends ChangeNotifier {
  static const String departmentsFolder = '04_Workspace/Departments';
  static const String templateRoot = 'assets/runtime_templates/department';

  /// Resolves the workspace folder for [department] under the Runtime Root.
  ///
  /// Returns null when no Runtime Root is selected or the Department folder
  /// does not exist.
  DepartmentWorkspace? resolve(String department) {
    final root = RuntimeFolderService.instance.runtimeRoot;
    if (root == null || root.isEmpty || department.isEmpty) return null;

    final path = '$root/$departmentsFolder/$department';
    final dir = Directory(path);
    if (!dir.existsSync()) return null;

    return DepartmentWorkspace(department: department, path: path);
  }

  /// Creates a new Department workspace with all template files.
  ///
  /// Returns true when created (or already existed), false otherwise.
  Future<bool> ensureWorkspace(String department) async {
    final root = RuntimeFolderService.instance.runtimeRoot;
    if (root == null || root.isEmpty || department.isEmpty) return false;

    final dir = Directory('$root/$departmentsFolder/$department');
    
    // Create directory if it doesn't exist
    try {
      if (!dir.existsSync()) {
        await dir.create(recursive: true);
        debugPrint('[DepartmentRouter] Created directory: ${dir.path}');
      }

      // Create workspace files from template
      await _createWorkspaceFiles(dir);
      
      // Refresh Runtime Explorer to show the new structure immediately
      RuntimeLoaderService.instance.load(root);
      
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('[DepartmentRouter] ensureWorkspace error: $e');
      return false;
    }
  }

  /// Creates all required files for a Department workspace.
  Future<void> _createWorkspaceFiles(Directory dir) async {
    // Copy README.md and START_HERE.md
    await _copyFileIfNotExists(
      File('$templateRoot/README.md'),
      File('${dir.path}/README.md'),
    );
    await _copyFileIfNotExists(
      File('$templateRoot/START_HERE.md'),
      File('${dir.path}/START_HERE.md'),
    );

    // Create subdirectories with .gitkeep files
    final subdirs = ['00_Inbox', '01_Working', '02_Review', '03_Completed'];
    for (final subdir in subdirs) {
      final subDir = Directory('${dir.path}/$subdir');
      if (!subDir.existsSync()) {
        await subDir.create();
        await File('${subDir.path}/.gitkeep').writeAsString('Empty folder');
      }
    }

    // Create Reports folder with README
    final reportsDir = Directory('${dir.path}/Reports');
    if (!reportsDir.existsSync()) {
      await reportsDir.create();
      await File('${reportsDir.path}/README.md').writeAsString(
        'All work reports produced by this Department should be saved here.\n\nReports should include:\n- Mission completion status\n- Results and outcomes\n- Any issues or blockers encountered\n- Recommendations for future work',
      );
    }
  }

  /// Copies a file from source to destination if destination doesn't exist.
  Future<void> _copyFileIfNotExists(File source, File destination) async {
    if (!destination.existsSync()) {
      await source.copy(destination.path);
      debugPrint('[DepartmentRouter] Created file: ${destination.path}');
    }
  }

  /// Creates a test file to validate Runtime Write capability.
  ///
  /// This file is created at: Architecture/00_Inbox/Bootstrap_Test.md
  /// It is used to verify that AOOS can successfully write to the Runtime filesystem.
  Future<bool> createBootstrapTestFile() async {
    final root = RuntimeFolderService.instance.runtimeRoot;
    if (root == null || root.isEmpty) return false;

    try {
      // Create Architecture/00_Inbox/ directory if it doesn't exist
      final architectureDir = Directory('$root/Architecture');
      if (!architectureDir.existsSync()) {
        await architectureDir.create(recursive: true);
      }

      final inboxDir = Directory('$root/Architecture/00_Inbox');
      if (!inboxDir.existsSync()) {
        await inboxDir.create(recursive: true);
      }

      // Create Bootstrap_Test.md in 00_Inbox
      final testFile = File('$inboxDir/Bootstrap_Test.md');
      await testFile.writeAsString(
        '# Bootstrap Test File\n\n'
        'This file validates that AOOS can successfully write to the Runtime filesystem.\n\n'
        'This test file was created at: ${DateTime.now().toIso8601String()}\n\n'
        '## Verification Steps\n\n'
        '1. Check Runtime Explorer immediately after creating this file\n'
        '2. The file should appear in Architecture/00_Inbox/\n'
        '3. Restart AOOS and verify the file still exists\n\n'
        '## Purpose\n\n'
        'This test ensures:\n'
        '- Runtime write operations work correctly\n'
        '- Files are created in the correct location\n'
        '- The Runtime Explorer updates immediately\n'
        '- Persisted data survives application restarts\n',
        flush: true,
      );

      debugPrint('[DepartmentRouter] Created bootstrap test file: ${testFile.path}');

      // Refresh Runtime Explorer to show the new file immediately
      RuntimeLoaderService.instance.load(root);

      return true;
    } catch (e) {
      debugPrint('[DepartmentRouter] Error creating bootstrap test file: $e');
      return false;
    }
  }

  /// The Department Workspace entry document (PR41).
  ///
  /// The standard entry order for every Department workspace is `START_HERE.md`
  /// first; when it does not exist the `README.md` is used instead. Returns
  /// null when the workspace folder is missing or has neither file.
  File? entryDocument(String department) {
    final workspace = resolve(department);
    if (workspace == null) return null;

    final startHere = File('${workspace.path}/START_HERE.md');
    if (startHere.existsSync()) return startHere;

    final readme = File('${workspace.path}/README.md');
    if (readme.existsSync()) return readme;

    return null;
  }

  /// Checks if workspace exists in the Runtime.
  bool workspaceExists(String department) {
    final workspace = resolve(department);
    return workspace != null;
  }
}
