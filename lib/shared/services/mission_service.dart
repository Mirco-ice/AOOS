import 'package:flutter/foundation.dart';
import '../models/mission.dart';

/// Creates and tracks Missions for the current session.
///
/// The Board creates a Mission (Assigned), a Department accepts it (Running),
/// saves its report (Review), and the Board completes it (Completed).
/// Missions are session-local; they are not written to the Runtime.
class MissionService extends ChangeNotifier {
  static final MissionService instance = MissionService();

  final List<Mission> _missions = [];
  int _nextNumber = 1;

  /// All missions created this session, oldest first.
  List<Mission> get missions => List.unmodifiable(_missions);

  /// The most recently created mission.
  Mission? get latestMission => _missions.isEmpty ? null : _missions.last;

  /// The most recent mission assigned to [department], if any.
  Mission? missionFor(String department) {
    for (final mission in _missions.reversed) {
      if (mission.department == department) return mission;
    }
    return null;
  }

  /// Creates a new Mission assigned to [department] in Assigned status.
  Mission createMission({
    required String title,
    required String description,
    required String department,
    String creator = 'Board',
    String workspace = 'board',
    String priority = 'normal',
  }) {
    final id = 'M-${_nextNumber.toString().padLeft(5, '0')}';
    _nextNumber++;
    final mission = Mission(
      id: id,
      title: title,
      description: description,
      creator: creator,
      workspace: workspace,
      department: department,
      priority: priority,
      status: MissionStatus.assigned,
      createdAt: DateTime.now(),
    );
    _missions.add(mission);
    notifyListeners();
    return mission;
  }

  /// Accepts the Mission: Assigned → Running.
  void acceptMission(String id) {
    final index = _indexOf(id);
    if (index < 0 || _missions[index].status != MissionStatus.assigned) {
      return;
    }
    _missions[index] = _missions[index].copyWith(status: MissionStatus.running);
    notifyListeners();
  }

  /// Marks the Mission as Review once its report is saved.
  void markReview(String id, String reportPath) {
    final index = _indexOf(id);
    if (index < 0 || _missions[index].status != MissionStatus.running) return;
    _missions[index] = _missions[index].copyWith(
      status: MissionStatus.review,
      reportPath: reportPath,
    );
    notifyListeners();
  }

  /// Completes the Mission: Review → Completed.
  void completeMission(String id) {
    final index = _indexOf(id);
    if (index < 0 || _missions[index].status != MissionStatus.review) return;
    _missions[index] = _missions[index].copyWith(
      status: MissionStatus.completed,
      completedAt: DateTime.now(),
    );
    notifyListeners();
  }

  int _indexOf(String id) => _missions.indexWhere((m) => m.id == id);
}
