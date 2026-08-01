import 'package:flutter/foundation.dart';

import 'runtime_manager.dart';
import 'runtime_object.dart';

/// Sort options for runtime object lists.
enum RuntimeSortOption { nameAsc, nameDesc, dateAsc, dateDesc }

/// Manages selection state (single + multi-select), filtering, and sorting.
/// Reads data from [RuntimeManager] and applies view-level transformations.
class RuntimeSelectionService extends ChangeNotifier {
  final RuntimeManager _manager;

  /// Currently selected object for single-selection mode.
  RuntimeObject? _selectedObject;

  /// Set of object ids in multi-selection mode.
  final Set<String> _selectedIds = {};

  /// Current search query.
  String _searchQuery = '';

  /// Current status filter (null = all).
  RuntimeObjectStatus? _statusFilter;

  /// Current type filter (null = all).
  RuntimeObjectType? _typeFilter;

  /// Current sort option.
  RuntimeSortOption _sortOption = RuntimeSortOption.nameAsc;

  RuntimeSelectionService(this._manager);

  // ---- Selection getters ----

  RuntimeObject? get selectedObject => _selectedObject;
  Set<String> get selectedIds => Set.unmodifiable(_selectedIds);
  bool get hasMultiSelection => _selectedIds.length > 1;

  /// Returns objects matching current filters, search, and sort.
  List<RuntimeObject> get filteredObjects {
    var objects = _manager.getAll();

    // Apply search filter
    if (_searchQuery.trim().isNotEmpty) {
      objects = _manager.search(_searchQuery);
    }

    // Apply status filter
    if (_statusFilter != null) {
      objects = objects.where((o) => o.status == _statusFilter).toList();
    }

    // Apply type filter
    if (_typeFilter != null) {
      objects = objects.where((o) => o.type == _typeFilter).toList();
    }

    // Apply sorting
    objects = _sortList(objects);

    return objects;
  }

  /// Check if an object id is currently selected.
  bool isSelected(String id) => _selectedIds.contains(id);

  /// All currently multi-selected objects.
  List<RuntimeObject> get selectedObjects {
    if (_selectedIds.isEmpty) return [];
    return _manager.getAll()
        .where((o) => _selectedIds.contains(o.id))
        .toList();
  }

  // ---- Filter setters ----

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setStatusFilter(RuntimeObjectStatus? status) {
    _statusFilter = status;
    notifyListeners();
  }

  void setTypeFilter(RuntimeObjectType? type) {
    _typeFilter = type;
    notifyListeners();
  }

  void setSortOption(RuntimeSortOption option) {
    _sortOption = option;
    notifyListeners();
  }

  /// Reset all filters and sort to defaults.
  void clearFilters() {
    _searchQuery = '';
    _statusFilter = null;
    _typeFilter = null;
    _sortOption = RuntimeSortOption.nameAsc;
    notifyListeners();
  }

  // ---- Selection methods ----

  /// Select a single object (clears multi-selection).
  void selectObject(RuntimeObject? object) {
    _selectedObject = object;
    if (object != null) {
      _selectedIds.clear();
      _selectedIds.add(object.id);
    } else {
      _selectedIds.clear();
    }
    notifyListeners();
  }

  /// Toggle multi-select for an object.
  void toggleMultiSelect(RuntimeObject object, {bool extendToLast = false}) {
    if (extendToLast && _selectedIds.isNotEmpty) {
      final allIds = _manager.getAll().map((o) => o.id).toList();
      final lastIdx = _selectedIds.lastWhere(
        (id) => allIds.contains(id),
        orElse: () => object.id,
      );
      final from = allIds.indexOf(lastIdx);
      final to = allIds.indexOf(object.id);
      final start = from < to ? from : to;
      final end = from < to ? to : from;
      for (var i = start; i <= end; i++) {
        _selectedIds.add(allIds[i]);
      }
    } else if (_selectedIds.contains(object.id)) {
      _selectedIds.remove(object.id);
    } else {
      _selectedIds.add(object.id);
    }
    _selectedObject = object;
    notifyListeners();
  }

  /// Clear multi-selection only (keeps single selection).
  void clearMultiSelection() {
    _selectedIds.clear();
    notifyListeners();
  }

  /// Clear all selection state.
  void clearAllSelection() {
    _selectedObject = null;
    _selectedIds.clear();
    notifyListeners();
  }

  // ---- CRUD delegation (forwards to RuntimeManager) ----

  Future<void> addObject(RuntimeObject object) => _manager.addObject(object);

  Future<void> removeObject(String id) => _manager.removeObject(id);

  Future<void> updateStatus(String id, RuntimeObjectStatus status) =>
      _manager.updateStatus(id, status);

  Future<void> renameObject(String id, String newTitle) =>
      _manager.renameObject(id, newTitle);

  Future<RuntimeObject?> duplicateObject(String id) =>
      _manager.duplicateObject(id);

  // ---- Sorting ----

  List<RuntimeObject> _sortList(List<RuntimeObject> list) {
    final sorted = List<RuntimeObject>.from(list);
    sorted.sort((a, b) {
      switch (_sortOption) {
        case RuntimeSortOption.nameAsc:
          return a.title.compareTo(b.title);
        case RuntimeSortOption.nameDesc:
          return b.title.compareTo(a.title);
        case RuntimeSortOption.dateAsc:
          return a.createdAt.compareTo(b.createdAt);
        case RuntimeSortOption.dateDesc:
          return b.createdAt.compareTo(a.createdAt);
      }
    });
    return sorted;
  }
}