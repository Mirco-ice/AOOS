import 'dart:io';
import 'package:flutter/foundation.dart';
import 'department_snapshot_service.dart';
import 'runtime_folder_service.dart';
import 'runtime_metadata_service.dart';

/// A single Runtime Object registered in the relation graph.
class RuntimeObjectNode {
  final String id;
  final String objectType;
  final String path;

  /// The object IDs listed in the `Related` metadata field, in order.
  final List<String> related;

  const RuntimeObjectNode({
    required this.id,
    required this.objectType,
    required this.path,
    required this.related,
  });
}

/// Indexes Runtime Object Relations straight from the official object
/// locations.
///
/// Only these four locations are ever scanned:
///  - `01_Governance/02_Board` (recursively)
///  - `02_Objects` (recursively)
///  - `04_Workspace/Departments/<dept>/Current.md`
///  - `04_Workspace/Departments/<dept>/Reports` (recursively)
///
/// The Runtime is never scanned as a whole and no arbitrary Markdown is read.
/// A file becomes an Object only when its metadata block declares a non-empty
/// `ObjectType` and `ID`; everything else is ignored.
///
/// Relations are read-only and never invented: they come exclusively from the
/// `Related` metadata field of the indexed objects. There is no object-specific
/// logic anywhere in this service.
///
/// The index is rebuilt fresh whenever the Runtime changes and is never
/// persisted; it lives only in memory for the current session.
class RuntimeRelationService extends ChangeNotifier {
  RuntimeRelationService._() {
    RuntimeFolderService.instance.addListener(_onRuntimeChanged);
    rebuild();
  }

  static final RuntimeRelationService instance = RuntimeRelationService._();

  String? _lastRoot;
  Map<String, RuntimeObjectNode> _nodes = <String, RuntimeObjectNode>{};

  /// The indexed object nodes keyed by their ID.
  List<RuntimeObjectNode> get objects => _nodes.values.toList();

  /// Rebuilds the index from the four official object locations of the
  /// currently selected Runtime root.
  void rebuild() {
    final root = RuntimeFolderService.instance.runtimeRoot;
    _lastRoot = root;
    final nodes = <String, RuntimeObjectNode>{};
    if (root != null && root.isNotEmpty) {
      _scanFolder('$root/01_Governance/02_Board', nodes);
      _scanFolder('$root/02_Objects', nodes);
      _scanDepartments(root, nodes);
    }
    _nodes = nodes;
    notifyListeners();
  }

  /// True when [id] is a known object in the index.
  bool exists(String id) => _nodes.containsKey(id);

  /// The node for [id], or null when the ID is unknown.
  RuntimeObjectNode? objectFor(String id) => _nodes[id];

  /// The object IDs that [id] declares as related in its metadata.
  ///
  /// Declared order is preserved; an ID is returned even when it is not itself
  /// indexed (the declaration comes from the file, never from the index).
  List<String> children(String id) {
    final node = _nodes[id];
    if (node == null) return const [];
    return node.related;
  }

  /// The object IDs whose `Related` field lists [id].
  List<String> parents(String id) {
    final parents = <String>[];
    for (final node in _nodes.values) {
      if (node.related.contains(id)) parents.add(node.id);
    }
    parents.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return parents;
  }

  /// All object IDs related to [id]: the union of its declared children and
  /// the objects that declare it. Deduplicated and sorted.
  List<String> relatedTo(String id) {
    final set = <String>{...children(id), ...parents(id)};
    final list = set.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list;
  }

  void _onRuntimeChanged() {
    final root = RuntimeFolderService.instance.runtimeRoot;
    final file = RuntimeFolderService.instance.selectedFile;
    final changedRoot = root != _lastRoot;
    // A freshly saved report or an updated snapshot selects a file inside an
    // official object location; rebuild then too so the index never goes stale.
    final selectedOfficial =
        file != null && _isOfficialObjectPath(file.path, root);
    if (changedRoot || selectedOfficial) rebuild();
  }

  /// True when [path] lives inside one of the four official object locations.
  bool _isOfficialObjectPath(String path, String? root) {
    if (root == null || root.isEmpty) return false;
    final board = '$root/01_Governance/02_Board';
    final objects = '$root/02_Objects';
    final departments = '$root/${RuntimeFolderService.departmentsFolder}';
    if (path.startsWith(board) ||
        path.startsWith(objects) ||
        path.startsWith(departments)) {
      return true;
    }
    return false;
  }

  /// Scans every Markdown file under [dirPath] recursively.
  void _scanFolder(String dirPath, Map<String, RuntimeObjectNode> nodes) {
    final dir = Directory(dirPath);
    if (!dir.existsSync()) return;
    try {
      for (final entity in dir.listSync(recursive: true, followLinks: false)) {
        if (FileSystemEntity.isDirectorySync(entity.path)) continue;
        final name = entity.path.split(RegExp(r'[/\\]')).last;
        if (!name.toLowerCase().endsWith('.md')) continue;
        _indexFile(File(entity.path), nodes);
      }
    } catch (e) {
      debugPrint('[RuntimeRelation] Failed to scan $dirPath: $e');
    }
  }

  /// Scans the department snapshot and Reports folder of every department.
  void _scanDepartments(String root, Map<String, RuntimeObjectNode> nodes) {
    for (final dept in RuntimeFolderService.instance.departments) {
      final currentPath = DepartmentSnapshotService.instance.pathFor(dept);
      if (currentPath.isNotEmpty && File(currentPath).existsSync()) {
        _indexFile(File(currentPath), nodes);
      }
      final reports =
          Directory('$root/${RuntimeFolderService.departmentsFolder}/$dept'
              '/Reports');
      if (reports.existsSync()) {
        _scanFolder(reports.path, nodes);
      }
    }
  }

  /// Registers [file] as an object when its metadata block declares an
  /// `ObjectType` and an `ID`. Files without a valid metadata block are not
  /// objects. The first file wins for a duplicate ID.
  void _indexFile(File file, Map<String, RuntimeObjectNode> nodes) {
    final String content;
    try {
      content = file.readAsStringSync();
    } catch (e) {
      debugPrint('[RuntimeRelation] Failed to read ${file.path}: $e');
      return;
    }
    if (content.trim().isEmpty) return;

    final doc = RuntimeMetadataService.instance.parse(content);
    final id = (doc.metadata['ID'] ?? '').trim();
    final objectType = (doc.metadata['ObjectType'] ?? '').trim();
    if (id.isEmpty || objectType.isEmpty) return;
    if (nodes.containsKey(id)) return;

    nodes[id] = RuntimeObjectNode(
      id: id,
      objectType: objectType,
      path: file.path,
      related: RuntimeMetadataService.splitList(doc.metadata['Related']),
    );
  }
}
