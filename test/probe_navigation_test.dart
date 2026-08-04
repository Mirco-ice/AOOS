import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aoos_workbench/app.dart';
import 'package:aoos_workbench/shared/localization/localization_service.dart';
import 'package:aoos_workbench/shared/services/mission_service.dart';
import 'package:aoos_workbench/shared/services/runtime_folder_service.dart';
import 'package:aoos_workbench/shared/widgets/board_workspace.dart';
import 'package:aoos_workbench/shared/widgets/department_workspace.dart';

Future<Directory> _makeFixture() async {
  final root = await Directory.systemTemp.createTemp('aoos_pr53_');
  Future<void> mk(String rel, String content) async {
    final file = File('${root.path}/$rel');
    await file.parent.create(recursive: true);
    await file.writeAsString(content);
  }

  await mk('START_HERE.md', '---\nObjectType: Runtime\nID: AOOS\n---\n');
  await mk('04_Workspace/Departments/Architecture/README.md',
      '# Architecture\n');
  await mk('04_Workspace/Departments/Product/README.md', '# Product\n');
  return root;
}

void main() {
  setUp(() => MissionService.instance.reset());

  testWidgets('PR53: Board "Open Workspace" button opens Department tab',
      (WidgetTester tester) async {
    late Directory root;
    await tester.runAsync(() async {
      root = await _makeFixture();
    });
    addTearDown(() => root.deleteSync(recursive: true));
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await LocalizationService.instance.load('en_US');
    });
    RuntimeFolderService.instance.setRootForTest(root.path);

    MissionService.instance.createMission(
      title: 'BOD-00001',
      description: 'Ship the MVP this quarter.',
      department: 'Product',
      priority: 'high',
    );

    await tester.pumpWidget(const AoosWorkbenchApp());
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();

    debugPrint('[PR53] DepartmentWorkspace before button: '
        '${find.byType(DepartmentWorkspace).evaluate().length}');

    // The pinned Board tab is active by default. Open the Mission Queue panel.
    await tester.ensureVisible(find.byType(BoardWorkspace));
    await tester.pump();

    // Expand the Mission Queue section and select the mission.
    final boardTexts = find
        .descendant(
          of: find.byType(BoardWorkspace),
          matching: find.byType(Text),
        )
        .evaluate()
        .map((e) => (e.widget as Text).data)
        .whereType<String>()
        .toList();
    debugPrint('[PR53] board texts: $boardTexts');
    await tester.ensureVisible(find.textContaining('M-00001'));
    await tester.tap(find.textContaining('M-00001'));
    await tester.pump();

    final openButton = find.text('Open Product Workspace');
    debugPrint('[PR53] open button found: ${openButton.evaluate().length}');
    await tester.ensureVisible(openButton);
    await tester.tap(openButton);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();

    debugPrint('[PR53] DepartmentWorkspace after button: '
        '${find.byType(DepartmentWorkspace).evaluate().length}');

    // Disposing the tree lets the pending Ollama/model timer finish so the
    // test ends cleanly (same pattern as probe_board_test). The Department
    // Workspace also schedules a 300ms bootstrap timer, so pump past it.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
