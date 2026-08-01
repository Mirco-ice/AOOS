/// Simple unique ID generator using timestamp + counter.
class _IdGenerator {
  static int _counter = 0;
  static String next() {
    _counter++;
    return '${DateTime.now().millisecondsSinceEpoch}_${_counter}';
  }
}

/// Represents a single log entry produced during workspace execution.
class LogEntry {
  final String id;
  final DateTime timestamp;
  final LogLevel level;
  final String message;

  const LogEntry({
    required this.id,
    required this.timestamp,
    required this.level,
    required this.message,
  });

  factory LogEntry.create({
    required LogLevel level,
    required String message,
  }) {
    return LogEntry(
      id: _IdGenerator.next(),
      timestamp: DateTime.now(),
      level: level,
      message: message,
    );
  }
}

/// Severity levels for log entries.
enum LogLevel {
  info,
  warning,
  error,
}

/// Represents output produced by a workspace session execution.
class WorkspaceOutput {
  final String id;
  final DateTime timestamp;
  final String content;

  const WorkspaceOutput({
    required this.id,
    required this.timestamp,
    required this.content,
  });

  factory WorkspaceOutput.create({
    required String content,
  }) {
    return WorkspaceOutput(
      id: _IdGenerator.next(),
      timestamp: DateTime.now(),
      content: content,
    );
  }
}

/// Represents a workspace execution session.
/// A Session is created when the user presses Execute and contains
/// associated outputs and log entries.
class WorkspaceSession {
  final String id;
  final String officeId;
  final DateTime createdAt;
  final List<WorkspaceOutput> outputs;
  final List<LogEntry> logEntries;

  const WorkspaceSession({
    required this.id,
    required this.officeId,
    required this.createdAt,
    this.outputs = const [],
    this.logEntries = const [],
  });

  /// Create a new session with initial output and log entry.
  factory WorkspaceSession.execute({
    required String officeId,
    required String prompt,
  }) {
    final sessionId = _IdGenerator.next();
    final now = DateTime.now();

    final output = WorkspaceOutput(
      id: _IdGenerator.next(),
      timestamp: now,
      content: '=== Session $sessionId ===\n'
          'Prompt: $prompt\n'
          'Status: completed\n'
          'Timestamp: ${now.toIso8601String()}',
    );

    final logEntry = LogEntry(
      id: _IdGenerator.next(),
      timestamp: now,
      level: LogLevel.info,
      message: 'Session $sessionId executed with prompt: "$prompt"',
    );

    return WorkspaceSession(
      id: sessionId,
      officeId: officeId,
      createdAt: now,
      outputs: [output],
      logEntries: [logEntry],
    );
  }
}