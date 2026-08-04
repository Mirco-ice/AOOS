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

Future<Directory> _makeFixture() async {
  final root = await Directory.systemTemp.createTemp('aoos_pr45_');
  Future<void> mk(String rel, String content) async {
    final file = File('${root.path}/$rel');
    await file.parent.create(recursive: true);
    await file.writeAsString(content);
  }

  await mk('START_HERE.md', '---\nObjectType: Runtime\nID: AOOS\n---\n');
  await mk('04_Workspace/Departments/Product/README.md', '# Product\n');
  await mk('01_Governance/02_Board/BOD-001.md',
      '---\nObjectType: BOD\nID: BOD-001\n---\n# BOD-001\n');
  return root;
}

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
  testWidgets('PR45 department mission workflow', (WidgetTester tester) async {
    late Directory root;
    await tester.runAsync(() async {
      root = await _makeFixture();
    });
    await _pumpApp(tester, root);

    // The Board creates a Mission for Product (Assigned).
    final mission = MissionService.instance.createMission(
      title: 'BOD-00001',
      description: 'Investigate the delivery pipeline.',
      department: 'Product',
      priority: 'high',
    );
    await tester.pump();

    // Department workspace shows the Mission as Assigned.
    await _openProductWorkspace(tester);
    expect(find.byType(DepartmentWorkspace), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(DepartmentWorkspace),
        matching: find.text('M-00001 · BOD-00001'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(DepartmentWorkspace),
        matching: find.text('Assigned'),
      ),
      findsOneWidget,
    );

    // Department accepts: Assigned -> Running.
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

    // No report yet: the submit action is a hint, not a button.
    expect(find.text('Run a task to produce a report first.'), findsOneWidget);

    // The Department executes in the chat; the run auto-saves a report.
    await tester.enterText(find.byType(TextField), 'Investigate the pipeline');
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(find.byIcon(Icons.play_arrow));
      await Future<void>.delayed(const Duration(milliseconds: 3500));
    });
    await tester.pump();
    expect(find.text('Status: Saved'), findsOneWidget);

    // Submit Work Report: Running -> Review with the saved report path.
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

    // Board completes the Review mission; report + Work Report are written.
    bool completed = false;
    await tester.runAsync(() async {
      completed = await MissionService.instance.completeMission(mission.id);
    });
    await tester.pump();
    expect(completed, isTrue);
    expect(
      MissionService.instance.missionFor('Product')!.status,
      MissionStatus.completed,
    );

    final reportsDir = Directory(
      '${root.path}/04_Workspace/Departments/Product/Reports',
    );
    final files = reportsDir.listSync().whereType<File>().toList();
    expect(
      files.where((f) => f.path.contains('M-00001')),
      isNotEmpty,
      reason: 'Mission report written to Runtime',
    );
    expect(
      files.where((f) => f.path.contains('WorkReport-')),
      isNotEmpty,
      reason: 'Work Report auto-created on completion',
    );

    // Board sees the Completed status in the Mission Queue.
    await tester.tap(
      find.descendant(
        of: find.byType(WorkspaceTabBar),
        matching: find.text('Board'),
      ),
    );
    await tester.pump();
    expect(find.text('Completed'), findsWidgets);

    await tester.runAsync(() async {
      await root.delete(recursive: true);
    });
  });
}
