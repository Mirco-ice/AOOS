import 'dart:io';
import 'runtime_folder_service.dart';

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
class DepartmentRouter {
  static const String departmentsFolder = '04_Workspace/Departments';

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
}
