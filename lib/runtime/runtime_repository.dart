import 'runtime_object.dart';

/// Persistent in-memory repository for [RuntimeObject] instances.
/// Provides CRUD operations and mock data generation for development.
class RuntimeRepository {
  final List<RuntimeObject> _objects = [];

  RuntimeRepository();

  /// All stored objects (modifiable reference kept internally).
  List<RuntimeObject> getAll() => List.unmodifiable(_objects);

  /// Find object by id.
  RuntimeObject? findById(String id) {
    try {
      return _objects.firstWhere((o) => o.id == id);
    } on StateError {
      return null;
    }
  }

  /// Find objects by type.
  List<RuntimeObject> findByType(RuntimeObjectType type) {
    return _objects.where((o) => o.type == type).toList();
  }

  /// Find objects by status.
  List<RuntimeObject> findByStatus(RuntimeObjectStatus status) {
    return _objects.where((o) => o.status == status).toList();
  }

  /// Search objects by query (matches id or title, case-insensitive).
  List<RuntimeObject> search(String query) {
    if (query.trim().isEmpty) return List.from(_objects);
    final lower = query.toLowerCase();
    return _objects
        .where(
          (o) => o.title.toLowerCase().contains(lower) ||
              o.id.toLowerCase().contains(lower),
        )
        .toList();
  }

  /// Add a new object. Throws if an object with the same id already exists.
  void add(RuntimeObject object) {
    if (findById(object.id) != null) {
      throw Exception('Object with id ${object.id} already exists');
    }
    _objects.add(object);
  }

  /// Remove an object by id. Returns true if removed.
  bool remove(String id) {
    final before = _objects.length;
    _objects.removeWhere((o) => o.id == id);
    return _objects.length < before;
  }

  /// Update the status of an object. Returns true if updated.
  bool updateStatus(String id, RuntimeObjectStatus status) {
    final obj = findById(id);
    if (obj == null) return false;
    obj.status = status;
    obj.touch();
    return true;
  }

  /// Update the title of an object. Returns true if updated.
  bool updateTitle(String id, String newTitle) {
    final obj = findById(id);
    if (obj == null) return false;
    obj.touch();
    // Use reflection-like approach: rebuild with new title
    _objects[_objects.indexOf(obj)] = RuntimeObject(
      id: obj.id,
      type: obj.type,
      title: newTitle,
      status: obj.status,
      createdAt: obj.createdAt,
      metadata: Map.of(obj.metadata),
    );
    return true;
  }

  /// Duplicate an object with a new id.
  RuntimeObject duplicate(String id) {
    final original = findById(id);
    if (original == null) {
      throw Exception('Object with id $id not found');
    }
    final copy = RuntimeObject(
      id: '${original.id}_copy_${DateTime.now().millisecondsSinceEpoch}',
      type: original.type,
      title: '${original.title} (Copy)',
      status: original.status,
      createdAt: DateTime.now(),
      metadata: Map.of(original.metadata),
    );
    add(copy);
    return copy;
  }

  /// Clear all objects.
  void clear() {
    _objects.clear();
  }

  /// Count of all objects.
  int get count => _objects.length;

  /// Count by type.
  Map<RuntimeObjectType, int> countByType() {
    final result = <RuntimeObjectType, int>{};
    for (final obj in _objects) {
      result[obj.type] = (result[obj.type] ?? 0) + 1;
    }
    return result;
  }

  /// Count by status.
  Map<RuntimeObjectStatus, int> countByStatus() {
    final result = <RuntimeObjectStatus, int>{};
    for (final obj in _objects) {
      result[obj.status] = (result[obj.status] ?? 0) + 1;
    }
    return result;
  }

  /// Seed with mock data for development.
  void seedMockData() {
    _objects.clear();
    _objects.addAll(generateMockObjects());
  }

  /// Generates deterministic mock runtime objects for development.
  static List<RuntimeObject> generateMockObjects() {
    final now = DateTime.now();

    return [
      // Boards
      RuntimeObject(
        id: 'board-001',
        type: RuntimeObjectType.board,
        title: 'Main Control Board',
        status: RuntimeObjectStatus.active,
        createdAt: now.subtract(const Duration(days: 30)),
        metadata: {'owner': 'Admin', 'capacity': '128 nodes'},
      ),
      RuntimeObject(
        id: 'board-002',
        type: RuntimeObjectType.board,
        title: 'Simulation Board',
        status: RuntimeObjectStatus.pending,
        createdAt: now.subtract(const Duration(days: 14)),
        metadata: {'owner': 'Research Team', 'capacity': '64 nodes'},
      ),

      // Departments
      RuntimeObject(
        id: 'dept-001',
        type: RuntimeObjectType.department,
        title: 'Operations Department',
        status: RuntimeObjectStatus.active,
        createdAt: now.subtract(const Duration(days: 90)),
        metadata: {'head': 'Dr. Chen', 'members': 12},
      ),
      RuntimeObject(
        id: 'dept-002',
        type: RuntimeObjectType.department,
        title: 'Research Department',
        status: RuntimeObjectStatus.active,
        createdAt: now.subtract(const Duration(days: 90)),
        metadata: {'head': 'Dr. Lin', 'members': 8},
      ),

      // Agents
      RuntimeObject(
        id: 'agent-001',
        type: RuntimeObjectType.agent,
        title: 'Data Collector Agent',
        status: RuntimeObjectStatus.active,
        createdAt: now.subtract(const Duration(days: 20)),
        metadata: {'version': '2.1.0', 'uptime': '99.7%'},
      ),
      RuntimeObject(
        id: 'agent-002',
        type: RuntimeObjectType.agent,
        title: 'Decision Engine Agent',
        status: RuntimeObjectStatus.active,
        createdAt: now.subtract(const Duration(days: 18)),
        metadata: {'version': '1.5.3', 'uptime': '98.2%'},
      ),
      RuntimeObject(
        id: 'agent-003',
        type: RuntimeObjectType.agent,
        title: 'Monitoring Agent',
        status: RuntimeObjectStatus.inactive,
        createdAt: now.subtract(const Duration(days: 10)),
        metadata: {'version': '0.9.1', 'uptime': '45.0%'},
      ),

      // Projects
      RuntimeObject(
        id: 'proj-001',
        type: RuntimeObjectType.project,
        title: 'AOOS Platform v2',
        status: RuntimeObjectStatus.active,
        createdAt: now.subtract(const Duration(days: 60)),
        metadata: {'budget': '\$500K', 'milestone': 'Phase 3'},
      ),
      RuntimeObject(
        id: 'proj-002',
        type: RuntimeObjectType.project,
        title: 'Knowledge Graph Integration',
        status: RuntimeObjectStatus.pending,
        createdAt: now.subtract(const Duration(days: 45)),
        metadata: {'budget': '\$200K', 'milestone': 'Planning'},
      ),

      // Tasks
      RuntimeObject(
        id: 'task-001',
        type: RuntimeObjectType.task,
        title: 'Implement real-time monitoring',
        status: RuntimeObjectStatus.active,
        createdAt: now.subtract(const Duration(days: 5)),
        metadata: {'assignee': 'Alice', 'priority': 'high'},
      ),
      RuntimeObject(
        id: 'task-002',
        type: RuntimeObjectType.task,
        title: 'Refactor agent communication layer',
        status: RuntimeObjectStatus.active,
        createdAt: now.subtract(const Duration(days: 7)),
        metadata: {'assignee': 'Bob', 'priority': 'medium'},
      ),
      RuntimeObject(
        id: 'task-003',
        type: RuntimeObjectType.task,
        title: 'Write integration tests for runtime',
        status: RuntimeObjectStatus.pending,
        createdAt: now.subtract(const Duration(days: 2)),
        metadata: {'assignee': 'Carol', 'priority': 'high'},
      ),
      RuntimeObject(
        id: 'task-004',
        type: RuntimeObjectType.task,
        title: 'Deploy staging environment',
        status: RuntimeObjectStatus.completed,
        createdAt: now.subtract(const Duration(days: 15)),
        metadata: {'assignee': 'Dave', 'priority': 'low'},
      ),

      // Knowledge
      RuntimeObject(
        id: 'know-001',
        type: RuntimeObjectType.knowledge,
        title: 'System Architecture Overview',
        status: RuntimeObjectStatus.active,
        createdAt: now.subtract(const Duration(days: 40)),
        metadata: {'author': 'Dr. Chen', 'entries': 42},
      ),
      RuntimeObject(
        id: 'know-002',
        type: RuntimeObjectType.knowledge,
        title: 'Agent Protocol Specification',
        status: RuntimeObjectStatus.active,
        createdAt: now.subtract(const Duration(days: 35)),
        metadata: {'author': 'Dr. Lin', 'entries': 28},
      ),
      RuntimeObject(
        id: 'know-003',
        type: RuntimeObjectType.knowledge,
        title: 'Runtime API Reference',
        status: RuntimeObjectStatus.active,
        createdAt: now.subtract(const Duration(days: 10)),
        metadata: {'author': 'Alice', 'entries': 56},
      ),

      // Observations
      RuntimeObject(
        id: 'obs-001',
        type: RuntimeObjectType.observation,
        title: 'CPU usage spike detected',
        status: RuntimeObjectStatus.active,
        createdAt: now.subtract(const Duration(hours: 3)),
        metadata: {'severity': 'warning', 'source': 'monitor-agent'},
      ),

      // Decisions
      RuntimeObject(
        id: 'dec-001',
        type: RuntimeObjectType.decision,
        title: 'Migrate to cloud infrastructure',
        status: RuntimeObjectStatus.completed,
        createdAt: now.subtract(const Duration(days: 25)),
        metadata: {'approvedBy': 'Board', 'effectiveDate': '2025-07-01'},
      ),

      // Documents
      RuntimeObject(
        id: 'doc-001',
        type: RuntimeObjectType.document,
        title: 'Deployment Runbook',
        status: RuntimeObjectStatus.active,
        createdAt: now.subtract(const Duration(days: 15)),
        metadata: {'pages': 24, 'format': 'PDF'},
      ),
    ];
  }
}