import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aoos_workbench/app.dart';
import 'package:aoos_workbench/shared/localization/localization_service.dart';
import 'package:aoos_workbench/shared/models/mission.dart';
import 'package:aoos_workbench/shared/services/mission_service.dart';
import 'package:aoos_workbench/shared/services/runtime_folder_service.dart';
import 'package:aoos_workbench/shared/widgets/department_workspace.dart';

Future<Directory> _makeFixture() async {
  final root = await Directory.systemTemp.createTemp('aoos_pr49_');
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

  test('PR49 missions are persisted as Runtime objects and reloaded',
      () async {
    final root = await _makeFixture();
    addTearDown(() => root.deleteSync(recursive: true));
    RuntimeFolderService.instance.setRootForTest(root.path);

    final m1 = MissionService.instance.createMission(
      title: 'Ship the MVP',
      description: 'Deliver the MVP this quarter.',
      department: 'Product',
      priority: 'high',
    );
    MissionService.instance.createMission(
      title: 'Harden the pipeline',
      description: 'Make the deployment pipeline reliable.',
      department: 'Architecture',
    );
    // Advance m1 to Review so status + report path must survive a reload.
    MissionService.instance.acceptMission(m1.id);
    MissionService.instance.markReview(
      m1.id,
      '$root/04_Workspace/Departments/Product/Reports/Mission-M-00001.md',
    );

    // Each Mission is a Markdown object under 02_Objects/Missions/.
    final missionsDir =
        Directory('${root.path}/${MissionService.missionsFolder}');
    expect(missionsDir.existsSync(), isTrue);
    final saved = missionsDir
        .listSync()
        .whereType<File>()
        .map((f) => f.path.split(RegExp(r'[/\\]')).last)
        .toList()
      ..sort();
    expect(saved, ['M-00001.md', 'M-00002.md']);

    // Simulate an AOOS restart: forget the session, re-select the Runtime,
    // and let the service reload from the Runtime.
    MissionService.instance.reset();
    RuntimeFolderService.instance.setRootForTest(root.path);
    expect(MissionService.instance.missions, hasLength(2));

    final restored = MissionService.instance.missionFor('Product')!;
    expect(restored.id, 'M-00001');
    expect(restored.title, 'Ship the MVP');
    expect(restored.description, 'Deliver the MVP this quarter.');
    expect(restored.department, 'Product');
    expect(restored.priority, 'high');
    expect(restored.status, MissionStatus.review);
    expect(
      restored.reportPath,
      '$root/04_Workspace/Departments/Product/Reports/Mission-M-00001.md',
    );

    // The next created Mission continues the numbering after the reload.
    final next = MissionService.instance.createMission(
      title: 'Third',
      description: 'Third mission.',
      department: 'Product',
    );
    expect(next.id, 'M-00003');
  });

  testWidgets(
      'PR49 restart restores Board Queue and Department Inbox consistently',
      (WidgetTester tester) async {
    late Directory root;
    await tester.runAsync(() async {
      root = await _makeFixture();
    });
    await _pumpApp(tester, root);

    // Session one: dispatch two Missions, advance one to Running.
    final m1 = MissionService.instance.createMission(
      title: 'Ship the MVP',
      description: 'Deliver the MVP this quarter.',
      department: 'Product',
      priority: 'high',
    );
    MissionService.instance.createMission(
      title: 'Harden the pipeline',
      description: 'Make the deployment pipeline reliable.',
      department: 'Architecture',
    );
    MissionService.instance.acceptMission(m1.id);
    await tester.pump();

    // Restart: clear the session, re-open the same Runtime.
    MissionService.instance.reset();
    RuntimeFolderService.instance.setRootForTest(root.path);
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();

    // Board Queue on the Board tab shows both Missions (M-00001 Running,
    // M-00002 Assigned) after the reload.
    expect(find.text('M-00001 · Ship the MVP'), findsOneWidget);
    expect(find.text('M-00002 · Harden the pipeline'), findsOneWidget);
    expect(find.text('Running'), findsWidgets);
    expect(find.text('Assigned'), findsWidgets);

    // Department Inbox shows the restored Mission for Product as Running.
    await _openProductWorkspace(tester);
    expect(find.byType(DepartmentWorkspace), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(DepartmentWorkspace),
        matching: find.text('M-00001 · Ship the MVP'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(DepartmentWorkspace),
        matching: find.text('Running'),
      ),
      findsOneWidget,
    );

    await tester.runAsync(() async {
      await root.delete(recursive: true);
    });
  });
}
