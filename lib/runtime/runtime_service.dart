import 'dart:io';
import 'package:flutter/foundation.dart';

import 'runtime_manager.dart';
import 'runtime_object.dart';
import 'runtime_selection_service.dart';

/// Represents a single entry in the Runtime filesystem tree.
class RuntimeEntry {
  final String name;
  final String path;
  final bool isDirectory;

  const RuntimeEntry({
    required this.name,
    required this.path,
    required this.isDirectory,
  });
}

/// Main service for the Runtime module.
///
/// Provides both filesystem-based directory browsing (entries) and
/// object-oriented runtime management (selection, filtering, CRUD).
/// The RuntimeObject architecture is preserved with RuntimeManager + RuntimeSelectionService.
class RuntimeService extends ChangeNotifier {
  final String _runtimePath;
  final RuntimeManager _manager;
  final RuntimeSelectionService _selectionService;

  List<RuntimeEntry> _entries = [];
  final Map<String, List<RuntimeEntry>> _folderContents = {};
  bool _isLoading = false;
  String? _error;

  // -- File editor state --
  String? _openFilePath;
  String? _openFileDisplayName;
  String _openFileContent = '';
  bool _hasUnsavedChanges = false;

  RuntimeService({String? runtimePath})
      : _runtimePath = runtimePath ?? 'runtime_data',
        _manager = RuntimeManager(),
        _selectionService = RuntimeSelectionService(RuntimeManager());

  // ---- Deletion of duplicate manager; share the same one ----
  RuntimeManager get manager => _manager;

  // ---- Filesystem entry getters ----

  bool get isLoading => _isLoading || _manager.isLoading;
  String? get error => _error;
  List<RuntimeEntry> get entries => _entries;

  List<RuntimeEntry> getFolderContents(String folderPath) {
    return _folderContents[folderPath] ?? [];
  }

  // ---- Object stats getters (delegated to RuntimeManager) ----

  int get totalCount => _manager.totalCount;
  int get activeCount => _manager.activeCount;
  int get pendingCount => _manager.pendingCount;
  int get completedCount => _manager.completedCount;
  Map<RuntimeObjectType, int> get countByType => _manager.countByType;

  // ---- Selection getters (delegated to RuntimeSelectionService) ----

  RuntimeObject? get selectedObject => _selectionService.selectedObject;
  Set<String> get selectedIds => _selectionService.selectedIds;
  bool get hasMultiSelection => _selectionService.hasMultiSelection;

  // ---- Filtered objects (delegated to RuntimeSelectionService) ----

  List<RuntimeObject> get filteredObjects => _selectionService.filteredObjects;

  // ---- Selection methods (delegated to RuntimeSelectionService) ----

  void selectObject(RuntimeObject? object) =>
      _selectionService.selectObject(object);

  bool isSelected(String id) => _selectionService.isSelected(id);

  // ---- Filter methods (delegated to RuntimeSelectionService) ----

  void setSearchQuery(String query) => _selectionService.setSearchQuery(query);

  void setStatusFilter(RuntimeObjectStatus? status) =>
      _selectionService.setStatusFilter(status);

  void setTypeFilter(RuntimeObjectType? type) =>
      _selectionService.setTypeFilter(type);

  void setSortOption(RuntimeSortOption option) =>
      _selectionService.setSortOption(option);

  // ---- CRUD methods (delegated to RuntimeManager) ----

  Future<void> addObject(RuntimeObject object) => _manager.addObject(object);

  Future<void> removeObject(String id) => _manager.removeObject(id);

  List<RuntimeObject> getByType(RuntimeObjectType type) =>
      _manager.getByType(type);

  /// All runtime objects (alias for getAll).
  List<RuntimeObject> get objects => _manager.getAll();

  // ---- File editor getters ----

  /// Whether a file is currently open in the editor.
  bool get hasOpenFile => _openFilePath != null;

  /// The display name of the open file (e.g. "main_control_board.md").
  String? get openFileDisplayName => _openFileDisplayName;

  /// The content of the open file.
  String get openFileContent => _openFileContent;

  /// Whether the open file has unsaved changes.
  bool get hasUnsavedChanges => _hasUnsavedChanges;

  // ---- File editor methods ----

  /// Opens a Markdown file from disk in the editor.
  Future<void> openFile(String relativePath) async {
    final fullPath = '$_runtimePath/$relativePath';
    final file = File(fullPath);

    try {
      if (!await file.exists()) {
        _error = 'File not found: $fullPath';
        notifyListeners();
        return;
      }

      _openFilePath = fullPath;
      _openFileDisplayName = file.uri.pathSegments.isEmpty
          ? relativePath
          : file.uri.pathSegments.last;
      _openFileContent = await file.readAsString();
      _hasUnsavedChanges = false;
      _error = null;
      notifyListeners();

      debugPrint('[RuntimeService] Opened file: $_openFilePath');
    } catch (e) {
      _error = 'Failed to open file: $e';
      debugPrint('[RuntimeService] Error opening file: $_error');
      notifyListeners();
    }
  }

  /// Updates the editor content (called when user types).
  void setFileContent(String content) {
    _openFileContent = content;
    _hasUnsavedChanges = true;
    notifyListeners();
  }

  /// Saves the current editor content back to disk.
  Future<void> saveFile() async {
    if (_openFilePath == null) return;

    try {
      final file = File(_openFilePath!);
      await file.writeAsString(_openFileContent);
      _hasUnsavedChanges = false;
      _error = null;
      notifyListeners();

      debugPrint('[RuntimeService] Saved file: $_openFilePath');
    } catch (e) {
      _error = 'Failed to save file: $e';
      notifyListeners();
      debugPrint('[RuntimeService] Error saving file: $_error');
    }
  }

  /// Closes the current file without saving.
  void closeFile() {
    _openFilePath = null;
    _openFileDisplayName = null;
    _openFileContent = '';
    _hasUnsavedChanges = false;
    notifyListeners();
  }

  // ---- Load filesystem entries + seed runtime objects ----

  Future<void> load() async {
    _isLoading = true;
    _error = null;
    await Future.wait([
      _loadFilesystem(),
      _manager.load(),
    ]);
    _isLoading = false;
    notifyListeners();
  }

  /// Reload everything.
  Future<void> refresh() async {
    await load();
  }

  /// Load the Runtime directory from the filesystem.
  Future<void> _loadFilesystem() async {
    _isLoading = true;
    _error = null;

    try {
      final dir = Directory(_runtimePath);
      if (!await dir.exists()) {
        _error = 'Runtime directory not found: $_runtimePath';
        _isLoading = false;
        notifyListeners();
        return;
      }

      final entries = <RuntimeEntry>[];

      await for (final entity in dir.list()) {
        final name = entity.uri.pathSegments.last;
        final relativePath =
            entity.path.substring(dir.path.length).replaceFirst('/', '');
        entries.add(RuntimeEntry(
          name: name,
          path: relativePath,
          isDirectory: entity is Directory,
        ));
      }

      // Sort: directories first, then files, both alphabetically.
      entries.sort((a, b) {
        if (a.isDirectory != b.isDirectory) {
          return a.isDirectory ? -1 : 1;
        }
        return a.name.compareTo(b.name);
      });

      _entries = entries;

      notifyListeners();

      // Pre-load contents of each top-level folder.
      _folderContents.clear();
      for (final entry in _entries) {
        if (entry.isDirectory) {
          final subDir = Directory('$_runtimePath/${entry.path}');
          if (await subDir.exists()) {
            final subEntries = <RuntimeEntry>[];
            await for (final subEntity in subDir.list()) {
              final subName = subEntity.uri.pathSegments.last;
              final subRelativePath = subEntity
                  .path
                  .substring(subDir.path.length)
                  .replaceFirst('/', '');
              // Only include markdown files.
              if (subEntity is File && subName.endsWith('.md')) {
                subEntries.add(RuntimeEntry(
                  name: subName,
                  path: subRelativePath.isEmpty ? subName : subRelativePath,
                  isDirectory: false,
                ));
              } else if (subEntity is Directory) {
                subEntries.add(RuntimeEntry(
                  name: subName,
                  path: subRelativePath.isEmpty ? subName : subRelativePath,
                  isDirectory: true,
                ));
              }
            }
            subEntries.sort((a, b) {
              if (a.isDirectory != b.isDirectory) {
                return a.isDirectory ? -1 : 1;
              }
              return a.name.compareTo(b.name);
            });
            _folderContents[entry.path] = subEntries;
          }
        }
      }

      debugPrint(
          '[RuntimeService] Loaded ${_entries.length} entries from $_runtimePath');
      if (_folderContents.isNotEmpty) {
        debugPrint(
            '[RuntimeService] Pre-loaded ${_folderContents.length} folders');
      }
    } catch (e) {
      _error = 'Failed to load runtime directory: $e';
      debugPrint('[RuntimeService] Error: $_error');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ---- Listen to underlying services and forward notifications ----

  void init() {
    _manager.addListener(() => notifyListeners());
    _selectionService.addListener(() => notifyListeners());
  }
}