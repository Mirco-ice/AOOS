import 'dart:io';
import 'package:flutter/foundation.dart';
import 'runtime_settings_service.dart';

/// A single entry in a locally browsed Runtime folder tree.
class RuntimeFolderEntry {
  final String name;
  final String path;
  final bool isDirectory;
  final bool isMarkdown;

  const RuntimeFolderEntry({
    required this.name,
    required this.path,
    required this.isDirectory,
    required this.isMarkdown,
  });
}

/// The workspace currently active for execution.
///
/// [board] governs (decisions, dispatch, review, closure); [department]
/// executes. Only one workspace is active at a time.
enum WorkspaceMode { board, department }

/// Browses a real local Runtime folder directly on the filesystem.
///
/// The selected Runtime root is remembered for the current session.
/// Read-only: folders and Markdown files are listed, never copied or imported.
class RuntimeFolderService extends ChangeNotifier {
  static final RuntimeFolderService instance = RuntimeFolderService();

  static const String departmentsFolder = '04_Workspace/Departments';

  /// The Governance folder at the Runtime Root.
  static const String governanceFolder = '01_Governance';

  /// The Board folder inside the Governance folder.
  static const String boardFolder = '02_Board';

  String? _rootPath;

  /// The Markdown file currently highlighted in the Runtime Explorer.
  /// Purely visual browsing; no content is read or used as context.
  File? _selectedFile;

  /// The currently selected Department, if any.
  String? _selectedDepartment;

  /// The active workspace. Selecting a Board switches to [WorkspaceMode.board]
  /// and clears the Department; selecting a Department switches back.
  WorkspaceMode _workspaceMode = WorkspaceMode.department;

  String? get rootPath => _rootPath;

  /// The Runtime Root of the currently selected folder.
  String? get runtimeRoot => _rootPath;

  bool get hasFolder => _rootPath != null;

  /// The file currently highlighted in the Runtime Explorer, if any.
  File? get selectedFile => _selectedFile;

  /// The currently selected Department, if any.
  String? get selectedDepartment => _selectedDepartment;

  /// The currently active workspace mode.
  WorkspaceMode get workspaceMode => _workspaceMode;

  /// Department folder names under `<root>/04_Workspace/Departments/`,
  /// sorted A-Z.
  List<String> get departments {
    final root = _rootPath;
    if (root == null || root.isEmpty) return const [];

    final dir = Directory('$root/$departmentsFolder');
    if (!dir.existsSync()) {
      debugPrint('[RuntimeFolderService] Departments folder missing: '
          '${dir.path}');
      return const [];
    }

    final names = <String>[];
    try {
      for (final entity in dir.listSync(followLinks: false)) {
        // A department is any path that is a directory, whether it is a
        // Directory or a Link pointing to a directory. The name comes from
        // the raw path (which has no trailing slash), not from uri segments.
        if (!FileSystemEntity.isDirectorySync(entity.path)) continue;
        final name = entity.path.split(RegExp(r'[/\\]')).last;
        if (name.isNotEmpty) names.add(name);
      }
    } catch (e) {
      debugPrint('[RuntimeFolderService] Error listing departments '
          '(${dir.path}): $e');
      return const [];
    }
    names.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return names;
  }

  /// Board folder paths found under `<root>/01_Governance/02_Board/`,
  /// recursively. Every directory discovered is treated as a Board folder;
  /// files are ignored. Sorted by path.
  List<String> get boards {
    final root = _rootPath;
    if (root == null || root.isEmpty) return const [];

    final dir = Directory('$root/$governanceFolder/$boardFolder');
    if (!dir.existsSync()) {
      debugPrint('[RuntimeFolderService] Board folder missing: ${dir.path}');
      return const [];
    }

    final paths = <String>[];
    try {
      for (final entity in dir.listSync(recursive: true, followLinks: false)) {
        // Include any directory, whether Directory or a Link to a directory.
        if (!FileSystemEntity.isDirectorySync(entity.path)) continue;
        final name = entity.path.split(RegExp(r'[/\\]')).last;
        if (name.isNotEmpty) paths.add(entity.path);
      }
    } catch (e) {
      debugPrint('[RuntimeFolderService] Error listing boards '
          '(${dir.path}): $e');
      return const [];
    }
    paths.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return paths;
  }

  /// Selects [department] (or clears when null) and switches the active
  /// workspace to [WorkspaceMode.department], deselecting the Board.
  void selectDepartment(String? department) {
    final changed = _selectedDepartment != department ||
        _workspaceMode != WorkspaceMode.department;
    _selectedDepartment = department;
    _workspaceMode = WorkspaceMode.department;
    if (changed) notifyListeners();
  }

  /// Selects the Board workspace, clearing the selected Department.
  ///
  /// The Board governs; it is not a Department and never executes like one.
  void selectBoard() {
    final changed = _selectedDepartment != null ||
        _workspaceMode != WorkspaceMode.board;
    _selectedDepartment = null;
    _workspaceMode = WorkspaceMode.board;
    if (changed) notifyListeners();
  }

  /// Creates a new Department folder with a README under
  /// `<root>/04_Workspace/Departments/<name>/`. Returns false when the name
  /// is empty, already exists, or the write fails.
  Future<bool> createDepartment(String name) async {
    final root = _rootPath;
    final trimmed = name.trim();
    if (root == null || root.isEmpty || trimmed.isEmpty) return false;

    final dir = Directory('$root/$departmentsFolder/$trimmed');
    try {
      if (dir.existsSync()) return false;
      await dir.create(recursive: true);
      await File('${dir.path}/README.md').writeAsString('# $trimmed\n');
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('[RuntimeFolderService] createDepartment error: $e');
      return false;
    }
  }

  /// The folder name of the selected Runtime root.
  String get rootName {
    if (_rootPath == null) return '';
    final segments = _rootPath!
        .split(RegExp(r'[/\\]'))
        .where((s) => s.isNotEmpty)
        .toList();
    return segments.isEmpty ? _rootPath! : segments.last;
  }

  /// Opens the native folder picker and remembers the chosen Runtime root.
  Future<String?> openFolderPicker() async {
    try {
      final result = await Process.run(
        'zenity',
        ['--file-selection', '--directory', '--title=Open Runtime Folder'],
      );
      if (result.exitCode != 0) {
        return null;
      }
      final path = (result.stdout as String).trim();
      if (path.isEmpty) return null;
      _rootPath = path;
      _selectedFile = null;
      _selectedDepartment = null;
      _workspaceMode = WorkspaceMode.department;
      notifyListeners();
      await RuntimeSettingsService.instance.save(path);
      return path;
    } catch (e) {
      debugPrint('[RuntimeFolderService] Folder picker error: $e');
      return null;
    }
  }

  /// Selects [path] as the Runtime root without the native folder picker.
  ///
  /// Used by the Native Runtime bootstrap to auto-select a Runtime on startup
  /// (PR56). The selection is not persisted here; [activate] in the bootstrap
  /// persists it after the Runtime is loaded and repaired.
  void selectRuntime(String path) {
    _rootPath = path;
    _selectedFile = null;
    _selectedDepartment = null;
    _workspaceMode = WorkspaceMode.department;
    notifyListeners();
  }

  /// Test-only: points the service at [path] without the native folder picker.
  /// Lets widget tests drive a real Runtime fixture directly.
  @visibleForTesting
  void setRootForTest(String path) {
    _rootPath = path;
    _selectedFile = null;
    _selectedDepartment = null;
    _workspaceMode = WorkspaceMode.department;
    notifyListeners();
  }

  /// Highlights a Markdown file in the Runtime Explorer.
  ///
  /// Browser-only: this only tracks which file is highlighted. The Agent
  /// context is loaded by the RuntimeLoader, never from this selection.
  Future<void> selectFile(File file) async {
    if (_selectedFile?.path == file.path) return;
    _selectedFile = file;
    notifyListeners();
  }

  /// Lists the folders and Markdown files inside [folderPath].
  List<RuntimeFolderEntry> listChildren(String folderPath) {
    final dir = Directory(folderPath);
    if (!dir.existsSync()) return const [];

    final entries = <RuntimeFolderEntry>[];
    try {
      for (final entity in dir.listSync(followLinks: false)) {
        // Name comes from the raw path, not from uri segments (a directory
        // URI ends with a slash, making its last segment empty).
        final name = entity.path.split(RegExp(r'[/\\]')).last;
        // A folder is any path that is a directory, whether a Directory or
        // a Link to a directory.
        final isDirectory = FileSystemEntity.isDirectorySync(entity.path);
        final isMarkdown = !isDirectory && name.toLowerCase().endsWith('.md');
        // Only folders and Markdown files are shown.
        if (!isDirectory && !isMarkdown) continue;
        entries.add(RuntimeFolderEntry(
          name: name,
          path: entity.path,
          isDirectory: isDirectory,
          isMarkdown: isMarkdown,
        ));
      }
    } catch (e) {
      debugPrint('[RuntimeFolderService] Error listing $folderPath: $e');
      return const [];
    }

    // Folders first, then files, both alphabetically.
    entries.sort((a, b) {
      if (a.isDirectory != b.isDirectory) {
        return a.isDirectory ? -1 : 1;
      }
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return entries;
  }
}
