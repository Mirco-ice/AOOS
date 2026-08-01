enum RuntimeObjectType {
  board,
  department,
  agent,
  project,
  task,
  knowledge,
  observation,
  decision,
  document,
}

enum RuntimeObjectStatus {
  active,
  inactive,
  pending,
  completed,
}

class RuntimeObject {
  final String id;
  final RuntimeObjectType type;
  final String title;
  RuntimeObjectStatus status;
  final DateTime createdAt;
  DateTime updatedAt;
  final Map<String, dynamic> metadata;

  RuntimeObject({
    required this.id,
    required this.type,
    required this.title,
    this.status = RuntimeObjectStatus.active,
    required this.createdAt,
    this.metadata = const {},
  }) : updatedAt = createdAt;

  void touch() {
    updatedAt = DateTime.now();
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'title': title,
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'metadata': metadata,
      };

  factory RuntimeObject.fromJson(Map<String, dynamic> json) {
    return RuntimeObject(
      id: json['id'] as String,
      type: RuntimeObjectType.values.byName(json['type'] as String),
      title: json['title'] as String,
      status: RuntimeObjectStatus.values.byName(json['status'] as String),
      createdAt: DateTime.parse(json['createdAt'] as String),
      metadata: Map<String, dynamic>.from(json['metadata'] as Map),
    );
  }

  @override
  String toString() => 'RuntimeObject($id, $type, $title)';
}