/// The lifecycle status of a [Mission].
enum MissionStatus { draft, assigned, running, review, completed, cancelled }

/// Human-readable label for a [MissionStatus].
extension MissionStatusLabel on MissionStatus {
  String get label {
    switch (this) {
      case MissionStatus.draft:
        return 'Draft';
      case MissionStatus.assigned:
        return 'Assigned';
      case MissionStatus.running:
        return 'Running';
      case MissionStatus.review:
        return 'Review';
      case MissionStatus.completed:
        return 'Completed';
      case MissionStatus.cancelled:
        return 'Cancelled';
    }
  }
}

/// A single Mission issued by the Board and executed by a Department.
///
/// Missions are the unit of work: the Board creates them, a Department
/// accepts and executes them, and the resulting Report belongs to the
/// Mission, not to a conversation.
class Mission {
  final String id;
  final String title;
  final String description;
  final String creator;
  final String workspace;
  final String department;
  final String priority;
  final MissionStatus status;
  final DateTime createdAt;
  final DateTime? completedAt;
  final String reportPath;

  const Mission({
    required this.id,
    required this.title,
    required this.description,
    required this.creator,
    required this.workspace,
    required this.department,
    this.priority = 'normal',
    this.status = MissionStatus.draft,
    required this.createdAt,
    this.completedAt,
    this.reportPath = '',
  });

  Mission copyWith({
    MissionStatus? status,
    DateTime? completedAt,
    String? reportPath,
  }) {
    return Mission(
      id: id,
      title: title,
      description: description,
      creator: creator,
      workspace: workspace,
      department: department,
      priority: priority,
      status: status ?? this.status,
      createdAt: createdAt,
      completedAt: completedAt ?? this.completedAt,
      reportPath: reportPath ?? this.reportPath,
    );
  }
}
