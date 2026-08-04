import '../models/mission.dart';

/// Builds the structured Work Report Markdown document that is created
/// automatically when a Mission is completed (PR40).
///
/// The Work Report is AOOS's formal organizational memory: a new Agent reads
/// it to learn what was done, where the work stopped, which files changed and
/// what should happen next.
///
/// The document always contains every section required by the dispatch spec:
///
///  - `# Mission` — Mission ID, Name, Department, Status, completion time.
///  - `# Summary` — what was completed.
///  - `# Modified Files` — the files touched by the work.
///  - `# Validation` — flutter analyze / flutter test / acceptance.
///  - `# Known Issues` — unresolved problems.
///  - `# Next Recommendation` — suggested next step.
///  - `# Handover` — progress, notes, suggested files, suggested next work.
///
/// Section bodies are extracted from the Mission's own report content when the
/// Agent used the same section headings; otherwise an explicit placeholder is
/// written so every field is always present.
class WorkReportBuilder {
  const WorkReportBuilder();

  /// Renders the Work Report for [mission].
  ///
  /// [reportContent] is the body of the Mission's report (the Agent's work
  /// result). [completedAt] defaults to [DateTime.now].
  String build({
    required Mission mission,
    required String reportContent,
    DateTime? completedAt,
  }) {
    final at = completedAt ?? DateTime.now();
    final sb = StringBuffer()
      ..writeln('# Mission')
      ..writeln()
      ..writeln('- Mission ID: ${mission.id}')
      ..writeln('- Mission Name: ${mission.title}')
      ..writeln('- Department: ${mission.department}')
      ..writeln('- Status: ${mission.status.label}')
      ..writeln('- 完成時間: ${_iso(at)}')
      ..writeln()
      ..writeln('# Summary')
      ..writeln()
      ..write(_section('Summary', reportContent,
          fallback: _firstLines(reportContent)))
      ..writeln()
      ..writeln()
      ..writeln('# Modified Files')
      ..writeln()
      ..write(_section('Modified Files', reportContent, fallback: '—'))
      ..writeln()
      ..writeln()
      ..writeln('# Validation')
      ..writeln()
      ..write(_section('Validation', reportContent, fallback: _validationDefault))
      ..writeln()
      ..writeln()
      ..writeln('# Known Issues')
      ..writeln()
      ..write(_section('Known Issues', reportContent, fallback: '—'))
      ..writeln()
      ..writeln()
      ..writeln('# Next Recommendation')
      ..writeln()
      ..write(_section('Next Recommendation', reportContent, fallback: '—'))
      ..writeln()
      ..writeln()
      ..writeln('# Handover')
      ..writeln()
      ..write(_section('Handover', reportContent,
          fallback: _handoverDefault(mission)));
    return sb.toString().trimRight();
  }

  /// The default Validation section: unknown results are explicit, never
  /// silently dropped.
  static const String _validationDefault =
      '- flutter analyze: 未執行\n- flutter test: 未執行\n- 驗收結果: 待確認';

  /// The default Handover section when the Agent did not provide one.
  static String _handoverDefault(Mission mission) {
    return '- 目前完成進度: ${mission.status.label}\n'
        '- 重要注意事項: 詳見 Mission 報告與上述各節。\n'
        '- 建議閱讀檔案: ${mission.reportPath.isEmpty ? '—' : mission.reportPath}\n'
        '- 建議接續工作: 依 Next Recommendation 進行。';
  }

  /// Extracts the body under a `# <name>` / `## <name>` heading inside
  /// [content], or returns [fallback] when the section is missing or empty.
  ///
  /// A section ends at the next Markdown heading of any level, so extraction
  /// never leaks into a following section.
  String _section(String name, String content, {required String fallback}) {
    final headerRe =
        RegExp(r'^#{1,6}\s*' + RegExp.escape(name) + r'\s*$',
            caseSensitive: false);
    final headingRe = RegExp(r'^#{1,6}\s');
    final body = <String>[];
    var capturing = false;
    for (final raw in content.split('\n')) {
      final line = raw.trimRight();
      if (headerRe.hasMatch(line.trim())) {
        capturing = true;
        continue;
      }
      if (capturing) {
        if (headingRe.hasMatch(line.trim())) break;
        body.add(line);
      }
    }
    final text = body.join('\n').trim();
    return text.isEmpty ? fallback : text;
  }

  /// A short excerpt of [content] used as the Summary fallback.
  String _firstLines(String content, {int max = 12}) {
    final body = content
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty && !line.startsWith('#'))
        .take(max)
        .join('\n');
    return body.trim().isEmpty ? '—' : body;
  }

  /// A `YYYY-MM-DD HH:MM:SS` timestamp.
  static String _iso(DateTime at) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${at.year}-${two(at.month)}-${two(at.day)} '
        '${two(at.hour)}:${two(at.minute)}:${two(at.second)}';
  }
}
