import 'package:flutter/foundation.dart';
import '../models/workspace_session.dart';

/// Manages workspace execution sessions for each office.
///
/// When the user presses Execute:
/// 1. A new [WorkspaceSession] is created for the current office.
/// 2. A new [WorkspaceOutput] is created and attached to the session.
/// 3. A [LogEntry] is added to the session log.
class WorkspaceSessionService extends ChangeNotifier {
  /// All sessions across all offices, keyed by office ID.
  final Map<String, List<WorkspaceSession>> _officeSessions = {};

  /// Currently active session per office (the latest one).
  final Map<String, String?> _activeSessionIds = {};

  /// Get all sessions for a specific office.
  List<WorkspaceSession> getSessions(String officeId) {
    return List.unmodifiable(_officeSessions[officeId] ?? const []);
  }

  /// Get the currently active session for an office.
  WorkspaceSession? getActiveSession(String officeId) {
    final sessionId = _activeSessionIds[officeId];
    if (sessionId == null) return null;
    final sessions = _officeSessions[officeId] ?? [];
    try {
      return sessions.firstWhere((s) => s.id == sessionId);
    } on StateError {
      return null;
    }
  }

  /// Get all sessions across all offices.
  List<WorkspaceSession> getAllSessions() {
    final all = <WorkspaceSession>[];
    for (final sessions in _officeSessions.values) {
      all.addAll(sessions);
    }
    // Sort by creation time, newest first.
    all.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return all;
  }

  /// Total number of sessions across all offices.
  int get totalSessionCount {
    int count = 0;
    for (final sessions in _officeSessions.values) {
      count += sessions.length;
    }
    return count;
  }

  /// Execute workflow: create session, create output, add log entry.
  ///
  /// Returns the newly created [WorkspaceSession].
  WorkspaceSession execute({
    required String officeId,
    required String prompt,
  }) {
    // Create session with output and log in a single factory call.
    final session = WorkspaceSession.execute(
      officeId: officeId,
      prompt: prompt,
    );

    // Store session.
    final sessions = _officeSessions[officeId] ?? [];
    sessions.add(session);
    _officeSessions[officeId] = sessions;

    // Track active session.
    _activeSessionIds[officeId] = session.id;

    notifyListeners();
    return session;
  }
}