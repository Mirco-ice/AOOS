import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:aoos_workbench/shared/models/mission.dart';
import 'package:aoos_workbench/shared/services/mission_service.dart';
import 'package:aoos_workbench/shared/services/runtime_folder_service.dart';
import 'package:aoos_workbench/shared/services/work_report_builder.dart';

void main() {
  const sectionedReport = '''
# Summary

Implemented the work report system for AOOS.

# Modified Files

- lib/shared/services/work_report_builder.dart
- lib/shared/services/mission_service.dart

# Validation

- flutter analyze: pass
- flutter test: pass
- 驗收結果: pass

# Known Issues

- Reports folder is created lazily.

# Next Recommendation

- Wire the Mission Review state into the Department workspace.

# Handover

- Progress: complete.
- Notes: none.
''';

  Mission mission({MissionStatus status = MissionStatus.completed}) {
    return Mission(
      id: 'M-00001',
      title: 'BOD-00001',
      description: 'A board decision.',
      creator: 'Board',
      workspace: 'board',
      department: 'Product',
      priority: 'high',
      status: status,
      createdAt: DateTime(2026, 8, 3, 10, 0, 0),
      completedAt: status == MissionStatus.completed
          ? DateTime(2026, 8, 3, 14, 30, 0)
          : null,
      reportPath: 'Product/Reports/PR-20260803-143000.md',
    );
  }

  group('WorkReportBuilder', () {
    test('contains every required section', () {
      final doc = WorkReportBuilder().build(
        mission: mission(),
        reportContent: sectionedReport,
        completedAt: DateTime(2026, 8, 3, 14, 30, 0),
      );

      for (final section in const [
        '# Mission',
        '# Summary',
        '# Modified Files',
        '# Validation',
        '# Known Issues',
        '# Next Recommendation',
        '# Handover',
      ]) {
        expect(doc, contains(section), reason: 'missing $section');
      }

      expect(doc, contains('Mission ID: M-00001'));
      expect(doc, contains('Mission Name: BOD-00001'));
      expect(doc, contains('Department: Product'));
      expect(doc, contains('Status: Completed'));
      expect(doc, contains('完成時間: 2026-08-03 14:30:00'));
    });

    test('extracts section bodies from the Mission report', () {
      final doc = WorkReportBuilder().build(
        mission: mission(),
        reportContent: sectionedReport,
      );

      expect(doc, contains('Implemented the work report system'));
      expect(
        doc,
        contains('lib/shared/services/work_report_builder.dart'),
      );
      expect(doc, contains('flutter analyze: pass'));
      expect(doc, contains('Reports folder is created lazily.'));
      expect(doc, contains('Wire the Mission Review state'));
      expect(doc, contains('Progress: complete.'));
    });

    test('falls back to placeholders when sections are missing', () {
      final doc = WorkReportBuilder().build(
        mission: mission(),
        reportContent: 'Just a plain agent reply without sections.',
      );

      expect(doc, contains('# Modified Files'));
      expect(doc, contains('# Known Issues'));
      expect(doc, contains('# Next Recommendation'));
      expect(doc, contains('# Handover'));
      // Summary falls back to an excerpt of the report body.
      expect(doc, contains('Just a plain agent reply'));
    });
  });

  group('MissionService.completeMission (PR40)', () {
    late Directory root;

    setUp(() async {
      root = await Directory.systemTemp.createTemp('aoos_pr40_');
      Future<void> mk(String rel, [String content = '']) async {
        final file = File('${root.path}/$rel');
        await file.parent.create(recursive: true);
        await file.writeAsString(content);
      }

      await mk('START_HERE.md', '# AOOS Runtime\n');
      await mk('00_Core/.keep');
      await mk('01_Governance/.keep');
      await mk('02_Objects/.keep');
      await mk('04_Workspace/Departments/Product/README.md', '# Product\n');
    });

    tearDown(() {
      root.deleteSync(recursive: true);
    });

    test('writes the Mission report and a Work Report to Runtime', () async {
      RuntimeFolderService.instance.setRootForTest(root.path);

      // A Review Mission whose report file exists on disk.
      final reportFile = File('${root.path}/tmp-report.md');
      await reportFile.writeAsString(sectionedReport);

      MissionService.instance.createMission(
        title: 'BOD-00001',
        description: 'A board decision.',
        department: 'Product',
        priority: 'high',
      );
      final mission = MissionService.instance.latestMission!;
      MissionService.instance.acceptMission(mission.id);
      MissionService.instance.markReview(mission.id, reportFile.path);

      final ok = await MissionService.instance.completeMission(mission.id);
      expect(ok, isTrue);

      final reportsDir = Directory(
        '${root.path}/04_Workspace/Departments/Product/Reports',
      );
      expect(reportsDir.existsSync(), isTrue);

      final files = reportsDir
          .listSync()
          .whereType<File>()
          .map((f) => f.path.split(RegExp(r'[/\\]')).last)
          .toList();
      expect(files.any((name) => name.startsWith('BOD-00001-M-')), isTrue,
          reason: 'Mission report should be written, got $files');
      final workReports =
          files.where((name) => name.startsWith('WorkReport-M-')).toList();
      expect(workReports, hasLength(1),
          reason: 'exactly one Work Report should be written, got $files');

      final workReport = File(
        '${reportsDir.path}/${workReports.first}',
      );
      final content = await workReport.readAsString();
      for (final section in const [
        '# Mission',
        '# Summary',
        '# Modified Files',
        '# Validation',
        '# Known Issues',
        '# Next Recommendation',
        '# Handover',
      ]) {
        expect(content, contains(section), reason: 'missing $section');
      }
      expect(content, contains('Mission ID: M-00001'));
      expect(content, contains('Department: Product'));

      // The Mission reflects completion and its real Runtime path.
      final completed =
          MissionService.instance.missions.firstWhere((m) => m.id == mission.id);
      expect(completed.status, MissionStatus.completed);
      expect(completed.completedAt, isNotNull);
      expect(completed.reportPath, contains('Reports/'));
    });
  });
}
