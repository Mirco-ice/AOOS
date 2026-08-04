import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aoos_workbench/app.dart';
import 'package:aoos_workbench/shared/localization/localization_service.dart';
import 'package:aoos_workbench/shared/models/mission.dart';
import 'package:aoos_workbench/shared/services/mission_service.dart';
import 'package:aoos_workbench/shared/services/runtime_folder_service.dart';
import 'package:aoos_workbench/shared/widgets/board_workspace.dart';
import 'package:aoos_workbench/shared/widgets/department_workspace.dart';

Future<Directory> _makeFixture() async {
  final root = await Directory.systemTemp.createTemp('aoos_pr48_');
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

  testWidgets('PR48 board assignment form creates a Mission live',
      (WidgetTester tester) async {
    late Directory root;
    await tester.runAsync(() async {
      root = await _makeFixture();
    });
    await _pumpApp(tester, root);

    // The Board tab is active by default and shows the assignment form.
    expect(find.byType(BoardWorkspace), findsOneWidget);

    final titleField = find.byKey(const Key('board_assign_title'));
    final deptField = find.byKey(const Key('board_assign_department'));
    final descField = find.byKey(const Key('board_assign_description'));

    // Fill the dispatch form: Title, Department, Description.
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

    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Create Mission'));
    await tester.tap(find.widgetWithText(FilledButton, 'Create Mission'));
    await tester.pump();

    // The Mission was created via the existing flow: Assigned to Product.
    final mission = MissionService.instance.missions.single;
    expect(mission.title, 'Ship the MVP');
    expect(mission.description, 'Deliver the MVP this quarter.');
    expect(mission.department, 'Product');
    expect(mission.status, MissionStatus.assigned);

    // The Mission Queue on the Board updates live: no refresh needed.
    expect(find.text('${mission.id} · Ship the MVP'), findsOneWidget);

    // The Department Inbox shows it immediately: no refresh needed.
    await _openProductWorkspace(tester);
    expect(find.byType(DepartmentWorkspace), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(DepartmentWorkspace),
        matching: find.text('${mission.id} · Ship the MVP'),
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

    await tester.runAsync(() async {
      await root.delete(recursive: true);
    });
  });
}
