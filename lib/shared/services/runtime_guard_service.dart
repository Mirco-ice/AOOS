import 'dart:io';
import 'package:flutter/foundation.dart';

/// Compares the filesystem against the Runtime Specification on startup.
///
/// The specification is read from `00_Core/Runtime_Structure.md` at the
/// Runtime Root. Unknown top-level folders are reported and never modified.
/// Tool folders (names starting with `.`) are not Runtime folders and are
/// never reported.
///
/// The Guard is part of the Runtime Explorer. It is read-only: it never
/// creates, hides, renames, moves or deletes anything.
class RuntimeGuardService extends ChangeNotifier {
  static final RuntimeGuardService instance = RuntimeGuardService();

  /// The Runtime Specification file, relative to the Runtime Root.
  static const String structureFile = '00_Core/Runtime_Structure.md';

  String? _scannedRoot;
  bool _scanned = false;
  bool _specLoaded = false;
  List<String> _allowedFolders = const [];
  List<String> _unknownFolders = const [];

  /// True after a Runtime root has been scanned against the specification.
  bool get scanned => _scanned;

  /// True when the Runtime Specification file was found and parsed.
  bool get specLoaded => _specLoaded;

  /// The top-level folder names defined by the Runtime Specification.
  List<String> get allowedFolders => _allowedFolders;

  /// Top-level folders present on disk but not defined by the specification.
  List<String> get unknownFolders => _unknownFolders;

  bool get hasUnknownFolders => _unknownFolders.isNotEmpty;

  /// Clears the last scan results.
  void reset() {
    _scannedRoot = null;
    _scanned = false;
    _specLoaded = false;
    _allowedFolders = const [];
    _unknownFolders = const [];
    notifyListeners();
  }

  /// Scans [root] against the Runtime Specification.
  ///
  /// Read-only: never creates, renames, moves or deletes anything. The same
  /// root is only scanned once.
  Future<void> scan(String root) async {
    if (_scannedRoot == root) return;
    _scannedRoot = root;
    _scanned = false;
    _specLoaded = false;
    _allowedFolders = const [];
    _unknownFolders = const [];

    if (root.isEmpty) {
      notifyListeners();
      return;
    }

    final spec = File('$root/$structureFile');
    if (!spec.existsSync()) {
      notifyListeners();
      return;
    }

    try {
      _allowedFolders = _parseAllowedFolders(spec.readAsLinesSync());
      _specLoaded = true;
      _unknownFolders = _findUnknownFolders(root, _allowedFolders.toSet());
    } catch (e) {
      debugPrint('[RuntimeGuard] Failed to scan $root: $e');
    }
    _scanned = true;
    notifyListeners();
  }

  /// Extracts allowed top-level folder names from the specification.
  ///
  /// A folder name is a line that is exactly `NN_Name`, optionally prefixed
  /// with a Markdown list marker or inline-code backticks. Descriptions and
  /// table rows are ignored.
  static List<String> _parseAllowedFolders(List<String> lines) {
    final names = <String>[];
    final folder = RegExp(r'^\s*(?:[-*+]|\d+[.)])?\s*`?(\d{2}_\S+)`?\s*$');
    for (final raw in lines) {
      final match = folder.firstMatch(raw);
      if (match == null) continue;
      final name = match.group(1)!;
      if (!names.contains(name)) names.add(name);
    }
    return names;
  }

  /// Lists top-level directories of [root] not defined by [allowed].
  ///
  /// Tool folders (names starting with `.`) are not Runtime folders and are
  /// never reported.
  static List<String> _findUnknownFolders(String root, Set<String> allowed) {
    final unknown = <String>[];
    try {
      final dir = Directory(root);
      if (!dir.existsSync()) return const [];
      for (final entity in dir.listSync(followLinks: false)) {
        if (!FileSystemEntity.isDirectorySync(entity.path)) continue;
        final name = entity.path.split(RegExp(r'[/\\]')).last;
        if (name.isEmpty || name.startsWith('.') || allowed.contains(name)) {
          continue;
        }
        unknown.add(name);
      }
    } catch (e) {
      debugPrint('[RuntimeGuard] Failed to list $root: $e');
      return const [];
    }
    unknown.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return unknown;
  }
}
