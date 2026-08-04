import 'dart:io';
import 'package:flutter/foundation.dart';
import 'runtime_folder_service.dart';
import 'runtime_metadata_service.dart';

/// The loading state of the [RuntimeLoaderService].
enum RuntimeLoadStatus { none, loading, loaded, error }

/// A single Runtime Object registered in the in-memory Runtime Index.
class RuntimeIndexEntry {
  final String id;
  final String objectType;
  final String relativePath;
  final Map<String, String> metadata;
  final List<String> relations;

  const RuntimeIndexEntry({
    required this.id,
    required this.objectType,
    required this.relativePath,
    required this.metadata,
    required this.relations,
  });
}

/// Opens, validates and indexes a Runtime directory.
///
/// AOOS has no Runtime loading capability today: the Explorer can browse,
/// the Board can read and the Department can work, but nothing opens and
/// indexes a Runtime as a whole. This service is the first loader.
///
/// Flow: pick a folder -> validate the Runtime structure -> on success build
/// an in-memory Runtime Index. On failure a validation error is reported and
/// nothing is loaded.
///
/// The index contains only locator data: Object ID, Object Type, Relative
/// Path, Metadata and Relations (from the `Related` metadata field). No
/// Markdown body is kept. Read-only: this service never writes, creates,
/// renames, moves or deletes anything inside the Runtime.
class RuntimeLoaderService extends ChangeNotifier {
  RuntimeLoaderService._() {
    RuntimeFolderService.instance.addListener(_onFolderChanged);
  }

  static final RuntimeLoaderService instance = RuntimeLoaderService._();

  RuntimeLoadStatus _status = RuntimeLoadStatus.none;
  String _error = '';
  String? _rootPath;
  List<RuntimeIndexEntry> _index = const [];

  /// The current loading status.
  RuntimeLoadStatus get status => _status;

  /// The validation error message when [status] is [RuntimeLoadStatus.error].
  String get error => _error;

  /// The loaded Runtime root, or null when nothing is loaded.
  String? get rootPath => _rootPath;

  /// True when a Runtime has been loaded successfully.
  bool get hasRuntime => _status == RuntimeLoadStatus.loaded;

  /// The in-memory Runtime Index (read-only). Empty until loaded.
  List<RuntimeIndexEntry> get index => _index;

  /// Top-level folders required for a folder to be a valid Runtime.
  static const List<String> requiredFolders = [
    '00_Core',
    '01_Governance',
    '02_Objects',
    '04_Workspace',
  ];

  /// Opens the native folder picker and loads the selected folder as a
  /// Runtime. Returns true when a valid Runtime was loaded, false when the
  /// picker was cancelled or the folder failed validation.
  Future<bool> openRuntime() async {
    final path = await RuntimeFolderService.instance.openFolderPicker();
    if (path == null || path.isEmpty) return false;
    return load(path);
  }

  /// Validates [path] and, when valid, builds the Runtime Index.
  ///
  /// On success [status] becomes [RuntimeLoadStatus.loaded]; on failure it
  /// becomes [RuntimeLoadStatus.error] with the validation message.
  Future<bool> load(String path) async {
    final problems = validate(path);
    if (problems.isNotEmpty) {
      _status = RuntimeLoadStatus.error;
      _error = problems.join('\n');
      _rootPath = path;
      _index = const [];
      notifyListeners();
      return false;
    }

    _status = RuntimeLoadStatus.loading;
    _rootPath = path;
    notifyListeners();

    _index = _buildIndex(path);
    _status = RuntimeLoadStatus.loaded;
    notifyListeners();
    return true;
  }

  /// Validates that [path] is a Runtime directory.
  ///
  /// Returns a list of human-readable problems; empty means valid. Checks:
  ///  - the path is a directory,
  ///  - `START_HERE.md` exists (boot entry point),
  ///  - every required top-level folder exists.
  ///
  /// Read-only: nothing on disk is modified during validation.
  List<String> validate(String path) {
    final problems = <String>[];

    final dir = Directory(path);
    if (!dir.existsSync()) {
      problems.add('Folder does not exist: $path');
      return problems;
    }
    if (!FileSystemEntity.isDirectorySync(path)) {
      problems.add('Not a directory: $path');
      return problems;
    }

    if (!File('$path/START_HERE.md').existsSync()) {
      problems.add('Missing START_HERE.md (boot entry point).');
    }
    for (final folder in requiredFolders) {
      if (!Directory('$path/$folder').existsSync()) {
        problems.add('Missing required folder: $folder');
      }
    }
    return problems;
  }

  /// Builds the in-memory Runtime Index from the official object locations.
  ///
  /// Only these locations are ever read:
  ///  - `01_Governance/02_Board` (recursively)
  ///  - `02_Objects` (recursively)
  ///  - `04_Workspace/Departments/<dept>/Current.md`
  ///  - `04_Workspace/Departments/<dept>/Reports` (recursively)
  ///
  /// A file becomes an Object only when its metadata block declares a
  /// non-empty `ObjectType` and `ID`. The Runtime is never scanned as a whole.
  List<RuntimeIndexEntry> _buildIndex(String root) {
    final entries = <RuntimeIndexEntry>[];
    _scanFolder('$root/01_Governance/02_Board', root, entries);
    _scanFolder('$root/02_Objects', root, entries);
    _scanDepartments(root, entries);

    entries.sort((a, b) {
      final byType = a.objectType.compareTo(b.objectType);
      if (byType != 0) return byType;
      return a.id.compareTo(b.id);
    });
    return entries;
  }

  /// Scans every Markdown file under [dirPath] recursively.
  void _scanFolder(String dirPath, String root, List<RuntimeIndexEntry> out) {
    final dir = Directory(dirPath);
    if (!dir.existsSync()) return;
    try {
      for (final entity in dir.listSync(recursive: true, followLinks: false)) {
        if (FileSystemEntity.isDirectorySync(entity.path)) continue;
        final name = entity.path.split(RegExp(r'[/\\]')).last;
        if (!name.toLowerCase().endsWith('.md')) continue;
        _indexFile(File(entity.path), root, out);
      }
    } catch (e) {
      debugPrint('[RuntimeLoader] Failed to scan $dirPath: $e');
    }
  }

  /// Scans the department snapshot and Reports folder of every department
  /// under `<root>/04_Workspace/Departments/`.
  void _scanDepartments(String root, List<RuntimeIndexEntry> out) {
    final departmentsDir =
        Directory('$root/${RuntimeFolderService.departmentsFolder}');
    if (!departmentsDir.existsSync()) return;
    try {
      for (final entity in departmentsDir.listSync(followLinks: false)) {
        if (!FileSystemEntity.isDirectorySync(entity.path)) continue;
        final deptPath = entity.path;
        final current = File('$deptPath/Current.md');
        if (current.existsSync()) _indexFile(current, root, out);
        final reports = Directory('$deptPath/Reports');
        if (reports.existsSync()) _scanFolder(reports.path, root, out);
      }
    } catch (e) {
      debugPrint('[RuntimeLoader] Failed to scan departments '
          '(${departmentsDir.path}): $e');
    }
  }

  /// Registers [file] in the index when its metadata block declares an
  /// `ObjectType` and an `ID`. Files without a valid metadata block are not
  /// objects.
  void _indexFile(File file, String root, List<RuntimeIndexEntry> out) {
    final content = _readSafe(file);
    if (content.trim().isEmpty) return;

    final doc = RuntimeMetadataService.instance.parse(content);
    final id = (doc.metadata['ID'] ?? '').trim();
    final objectType = (doc.metadata['ObjectType'] ?? '').trim();
    if (id.isEmpty || objectType.isEmpty) return;

    out.add(RuntimeIndexEntry(
      id: id,
      objectType: objectType,
      relativePath: _relativePath(file.path, root),
      metadata: Map.of(doc.metadata),
      relations: RuntimeMetadataService.splitList(doc.metadata['Related']),
    ));
  }

  /// The [path] relative to the Runtime [root].
  static String _relativePath(String path, String root) {
    if (!path.startsWith(root)) return path;
    return path.substring(root.length).replaceFirst(RegExp(r'^[/\\]+'), '');
  }

  /// Reads [file], returning an empty string on failure.
  String _readSafe(File file) {
    try {
      return file.readAsStringSync();
    } catch (e) {
      debugPrint('[RuntimeLoader] Error reading ${file.path}: $e');
      return '';
    }
  }

  /// Clears the load state whenever the selected Runtime folder changes
  /// outside the loader (e.g. a fresh folder was picked by another panel).
  void _onFolderChanged() {
    final root = RuntimeFolderService.instance.runtimeRoot;
    if (root == _rootPath) return;
    _rootPath = root;
    _status = RuntimeLoadStatus.none;
    _error = '';
    _index = const [];
    notifyListeners();
  }
}
