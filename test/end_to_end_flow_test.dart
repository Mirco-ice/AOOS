import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aoos_workbench/app.dart';
import 'package:aoos_workbench/shared/localization/localization_service.dart';
import 'package:aoos_workbench/shared/models/mission.dart';
import 'package:aoos_workbench/shared/services/mission_service.dart';
import 'package:aoos_workbench/shared/services/runtime_folder_service.dart';
import 'package:aoos_workbench/shared/widgets/department_workspace.dart';
import 'package:aoos_workbench/shared/widgets/workspace_tabs.dart';

/// Builds a real Runtime fixture on disk. Must be called inside
/// `tester.runAsync` because real file IO does not progress in the fake-async
/// test zone.
Future<Directory> _makeFixture() async {
  final root = await Directory.systemTemp.createTemp('aoos_e2e_');
  Future<void> mk(String rel, String content) async {
    final file = File('${root.path}/$rel');
    await file.parent.create(recursive: true);
    await file.writeAsString(content);
  }

  await mk('START_HERE.md', '---\nObjectType: Runtime\nID: AOOS\n---\n');
  await mk('04_Workspace/Departments/Product/README.md', '# Product\n');
  await mk('04_Workspace/Departments/Architecture/README.md',
      '# Architecture\n');
  await mk('01_Governance/02_Board/BOD-001.md',
      '---\nObjectType: BOD\nID: BOD-001\n---\n# BOD-001\n');
  return root;
}

/// Pumps the real Workbench on a desktop-size surface and lets the real file
/// IO (localization boot + Runtime reads) complete.
Future<void> _pumpApp(WidgetTester tester, Directory root) async {
  tester.view.physicalSize = const Size(1600, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.runAsync(() async {
    await LocalizationService.instance.load('en_US');
  });

  RuntimeFolderService.instance.setRootForTest(root.path);

  await tester.pumpWidget(const AoosWorkbenchApp());
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump();
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  });
  await tester.pump();
}

/// Opens the Product Department Workspace and lets its entry file load.
Future<void> _openProductWorkspace(WidgetTester tester) async {
  await tester.tap(find.text('📦  Product'));
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() async {
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 80));
      await tester.pump();
    });
  }
  await tester.pump();
}

void main() {
  setUp(() => MissionService.instance.reset());

  testWidgets(
    'E2E: Board dispatch → Department accept/continue/submit → Board review '
    '→ complete → restart restores Mission + Report',
    (WidgetTester tester) async {
      late Directory root;
      await tester.runAsync(() async {
        root = await _makeFixture();
      });

      // ===== Session one: full working cycle. =====
      await _pumpApp(tester, root);

      // 1) Board creates the Mission via the dispatch form (PR48).
      final titleField = find.byKey(const Key('board_assign_title'));
      final deptField = find.byKey(const Key('board_assign_department'));
      final descField = find.byKey(const Key('board_assign_description'));

      await tester.ensureVisible(titleField);
      await tester.enterText(titleField, 'Ship the MVP');
      await tester.pump();
      await tester.ensureVisible(deptField);
      await tester.tap(
        find.descendant(
          of: deptField,
          matching: find.byType(DropdownButton<String>),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text('Product').last);
      await tester.pump();
      await tester.ensureVisible(descField);
      await tester.enterText(descField, 'Deliver the MVP this quarter.');
      await tester.pump();
      await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Create Mission'),
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Create Mission'));
      await tester.pump();

      final mission = MissionService.instance.missions.single;
      expect(mission.status, MissionStatus.assigned);
      expect(
        find.text('${mission.id} · Ship the MVP'),
        findsOneWidget,
        reason: 'Board Mission Queue shows the new Mission',
      );

      // 2) Open the Product Department Workspace.
      await _openProductWorkspace(tester);
      expect(find.byType(DepartmentWorkspace), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(DepartmentWorkspace),
          matching: find.text('${mission.id} · Ship the MVP'),
        ),
        findsOneWidget,
        reason: 'Department Inbox shows the assigned Mission',
      );
      expect(
        find.descendant(
          of: find.byType(DepartmentWorkspace),
          matching: find.text('Assigned'),
        ),
        findsOneWidget,
      );

      // 3) Accept Mission: Assigned -> Running.
      await tester.tap(find.widgetWithText(FilledButton, 'Accept Mission'));
      await tester.pump();
      expect(
        MissionService.instance.missionFor('Product')!.status,
        MissionStatus.running,
      );
      expect(
        find.descendant(
          of: find.byType(DepartmentWorkspace),
          matching: find.text('Running'),
        ),
        findsOneWidget,
      );

      // 4) No report yet: the Running tile shows the produce-report hint.
      expect(
        find.text('Run a task to produce a report first.'),
        findsOneWidget,
      );

      // 5) Continue Mission: the Department works in the chat.
      await tester.tap(find.widgetWithText(OutlinedButton, 'Continue'));
      await tester.pump();
      await tester.enterText(
        find.byType(TextField),
        'Investigate the pipeline',
      );
      await tester.pump();
      await tester.runAsync(() async {
        await tester.tap(find.byIcon(Icons.play_arrow));
        // Mock Agent: 5 steps x 400 ms = 2 s, plus the auto-save write.
        await Future<void>.delayed(const Duration(milliseconds: 3500));
      });
      await tester.pump();
      expect(find.text('Status: Saved'), findsOneWidget);

      // 6) Submit Work Report: Running -> Review with the saved report path.
      await tester.tap(find.widgetWithText(FilledButton, 'Submit Work Report'));
      await tester.pump();
      expect(
        MissionService.instance.missionFor('Product')!.status,
        MissionStatus.review,
      );
      expect(
        find.descendant(
          of: find.byType(DepartmentWorkspace),
          matching: find.text('Review'),
        ),
        findsOneWidget,
      );

      // 7) Board Review: switch to the Board, select the Review Mission.
      await tester.tap(
        find.descendant(
          of: find.byType(WorkspaceTabBar),
          matching: find.text('Board'),
        ),
      );
      await tester.pump();
      expect(find.text('${mission.id} · Ship the MVP'), findsOneWidget);
      expect(find.text('Review'), findsOneWidget);
      await tester.tap(find.text('${mission.id} · Ship the MVP'));
      await tester.pump();

      // 8) Complete the Mission: Review -> Completed, report + Work Report
      // written to the Runtime. The tap fires inside a real-async window so
      // completeMission's Runtime writes finish like the chat auto-save does.
      await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Mark Completed'),
      );
      await tester.runAsync(() async {
        await tester.tap(find.widgetWithText(FilledButton, 'Mark Completed'));
        await Future<void>.delayed(const Duration(milliseconds: 800));
      });
      await tester.pump();
      expect(
        MissionService.instance.missionFor('Product')!.status,
        MissionStatus.completed,
      );

      // 9) Runtime persistence: Mission report + Work Report on disk.
      final reportsDir = Directory(
        '${root.path}/04_Workspace/Departments/Product/Reports',
      );
      expect(reportsDir.existsSync(), isTrue);
      final reportFiles = reportsDir
          .listSync()
          .whereType<File>()
          .map((f) => f.path)
          .toList();
      expect(
        reportFiles.where((p) => p.contains(mission.id)),
        isNotEmpty,
        reason: 'Mission report written to the Runtime',
      );
      expect(
        reportFiles.where((p) => p.contains('WorkReport-')),
        isNotEmpty,
        reason: 'Work Report auto-created on completion',
      );

      // ===== 10) Restart AOOS: forget the session, reopen the same Runtime.
      MissionService.instance.reset();
      RuntimeFolderService.instance.setRootForTest(root.path);
      await tester.pump();
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();

      // Mission restored from the persisted Markdown object.
      final restored = MissionService.instance.missionFor('Product');
      expect(restored, isNotNull, reason: 'Mission survives a restart');
      expect(restored!.id, mission.id);
      expect(restored.status, MissionStatus.completed);

      // Report restored: the completed Mission points at a real report file.
      expect(restored.reportPath, isNotEmpty);
      expect(
        File(restored.reportPath).existsSync(),
        isTrue,
        reason: 'Report file survives a restart',
      );

      await tester.runAsync(() async {
        await root.delete(recursive: true);
      });
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
