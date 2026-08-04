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
  final root = await Directory.systemTemp.createTemp('aoos_pr47_');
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

  testWidgets('PR47 department inbox: assigned visible and groups update live',
      (WidgetTester tester) async {
    late Directory root;
    await tester.runAsync(() async {
      root = await _makeFixture();
    });
    await _pumpApp(tester, root);

    // Board creates two Missions for Product (both Assigned).
    final missionA = MissionService.instance.createMission(
      title: 'BOD-00001',
      description: 'Investigate the delivery pipeline.',
      department: 'Product',
      priority: 'high',
    );
    final missionB = MissionService.instance.createMission(
      title: 'BOD-00002',
      description: 'Refresh the department README.',
      department: 'Product',
    );
    await tester.pump();

    await _openProductWorkspace(tester);
    expect(find.byType(DepartmentWorkspace), findsOneWidget);

    // Both missions are listed in the Department Inbox as Assigned.
    expect(
      find.descendant(
        of: find.byType(DepartmentWorkspace),
        matching: find.text('${missionA.id} · BOD-00001'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(DepartmentWorkspace),
        matching: find.text('${missionB.id} · BOD-00002'),
      ),
      findsOneWidget,
    );

    // Accept mission A: it moves to Running, B stays Assigned (live update).
    await tester.tap(find.widgetWithText(FilledButton, 'Accept Mission').first);
    await tester.pump();
    expect(
      MissionService.instance.missionFor('Product')!.status,
      MissionStatus.running,
    );

    await tester.runAsync(() async {
      await root.delete(recursive: true);
    });
  });

  testWidgets('PR47 department inbox: Running -> Review -> Completed live flow',
      (WidgetTester tester) async {
    late Directory root;
    await tester.runAsync(() async {
      root = await _makeFixture();
    });
    await _pumpApp(tester, root);

    final mission = MissionService.instance.createMission(
      title: 'BOD-00001',
      description: 'Investigate the delivery pipeline.',
      department: 'Product',
      priority: 'high',
    );
    await tester.pump();

    await _openProductWorkspace(tester);

    // Accept: Assigned -> Running.
    await tester.tap(find.widgetWithText(FilledButton, 'Accept Mission'));
    await tester.pump();
    expect(
      MissionService.instance.missionFor('Product')!.status,
      MissionStatus.running,
    );

    // No report yet: the running tile shows the produce-report hint.
    expect(find.text('Run a task to produce a report first.'), findsOneWidget);

    // Execute in the chat; the run auto-saves a report.
    await tester.enterText(find.byType(TextField), 'Investigate the pipeline');
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(find.byIcon(Icons.play_arrow));
      await Future<void>.delayed(const Duration(milliseconds: 3500));
    });
    await tester.pump();
    expect(find.text('Status: Saved'), findsOneWidget);

    // Submit Work Report: Running -> Review.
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

    // Board completes: Review -> Completed (live update in the Inbox).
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
    expect(
      find.descendant(
        of: find.byType(DepartmentWorkspace),
        matching: find.text('Completed'),
      ),
      findsOneWidget,
    );

    await tester.runAsync(() async {
      await root.delete(recursive: true);
    });
  });

  testWidgets('PR47 department inbox: mission report can be opened directly',
      (WidgetTester tester) async {
    late Directory root;
    await tester.runAsync(() async {
      root = await _makeFixture();
    });
    await _pumpApp(tester, root);

    MissionService.instance.createMission(
      title: 'BOD-00001',
      description: 'Investigate the delivery pipeline.',
      department: 'Product',
    );
    await tester.pump();

    await _openProductWorkspace(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Accept Mission'));
    await tester.pump();

    // Produce + submit the report so the mission carries a report path.
    await tester.enterText(find.byType(TextField), 'Investigate the pipeline');
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(find.byIcon(Icons.play_arrow));
      await Future<void>.delayed(const Duration(milliseconds: 3500));
    });
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Submit Work Report'));
    await tester.pump();

    // Open the mission's submitted report in a Document tab.
    await tester.tap(
      find.descendant(
        of: find.byType(DepartmentWorkspace),
        matching: find.widgetWithText(OutlinedButton, 'Open'),
      ),
    );
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();

    // A read-only Document tab is opened with the report file name.
    expect(find.byType(DocumentTab), findsOneWidget);

    await tester.runAsync(() async {
      await root.delete(recursive: true);
    });
  });
}
