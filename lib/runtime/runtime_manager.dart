import 'package:flutter/foundation.dart';

import 'runtime_object.dart';
import 'runtime_repository.dart';

/// Orchestrates runtime object lifecycle: loading, CRUD operations, and error handling.
/// Delegates data persistence to [RuntimeRepository].
class RuntimeManager extends ChangeNotifier {
  final RuntimeRepository _repository;
  bool _isLoading = false;
  String? _error;

  RuntimeManager({RuntimeRepository? repository})
      : _repository = repository ?? RuntimeRepository();

  /// Whether a loading operation is in progress.
  bool get isLoading => _isLoading;

  /// The last error message, if any.
  String? get error => _error;

  /// Total number of objects in the repository.
  int get totalCount => _repository.count;

  /// Number of active objects.
  int get activeCount =>
      _repository.findByStatus(RuntimeObjectStatus.active).length;

  /// Number of pending objects.
  int get pendingCount =>
      _repository.findByStatus(RuntimeObjectStatus.pending).length;

  /// Number of completed objects.
  int get completedCount =>
      _repository.findByStatus(RuntimeObjectStatus.completed).length;

  /// Count of objects grouped by type.
  Map<RuntimeObjectType, int> get countByType => _repository.countByType();

  /// Load initial data (seeds mock data in development).
  Future<void> load() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Simulate async loading delay for UI feedback.
      await Future.delayed(const Duration(milliseconds: 300));
      _repository.seedMockData();
    } catch (e) {
      _error = 'Failed to load runtime objects: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Add a new object.
  Future<void> addObject(RuntimeObject object) async {
    _error = null;
    try {
      _repository.add(object);
      notifyListeners();
    } catch (e) {
      _error = 'Failed to add object: $e';
      notifyListeners();
    }
  }

  /// Remove an object by id.
  Future<void> removeObject(String id) async {
    _error = null;
    try {
      _repository.remove(id);
      notifyListeners();
    } catch (e) {
      _error = 'Failed to remove object: $e';
      notifyListeners();
    }
  }

  /// Update the status of an object.
  Future<void> updateStatus(String id, RuntimeObjectStatus status) async {
    _error = null;
    try {
      _repository.updateStatus(id, status);
      notifyListeners();
    } catch (e) {
      _error = 'Failed to update status: $e';
      notifyListeners();
    }
  }

  /// Update the title of an object.
  Future<void> renameObject(String id, String newTitle) async {
    _error = null;
    try {
      _repository.updateTitle(id, newTitle);
      notifyListeners();
    } catch (e) {
      _error = 'Failed to rename object: $e';
      notifyListeners();
    }
  }

  /// Duplicate an object.
  Future<RuntimeObject?> duplicateObject(String id) async {
    _error = null;
    try {
      final copy = _repository.duplicate(id);
      notifyListeners();
      return copy;
    } catch (e) {
      _error = 'Failed to duplicate object: $e';
      notifyListeners();
      return null;
    }
  }

  /// Find an object by id.
  RuntimeObject? findById(String id) => _repository.findById(id);

  /// Get all objects.
  List<RuntimeObject> getAll() => _repository.getAll();

  /// Get objects filtered by type.
  List<RuntimeObject> getByType(RuntimeObjectType type) =>
      _repository.findByType(type);

  /// Get objects filtered by status.
  List<RuntimeObject> getByStatus(RuntimeObjectStatus status) =>
      _repository.findByStatus(status);

  /// Search objects by query string.
  List<RuntimeObject> search(String query) => _repository.search(query);

  /// Clear error state.
  void clearError() {
    _error = null;
    notifyListeners();
  }

  /// Clear all data.
  void clearAll() {
    _repository.clear();
    notifyListeners();
  }
}