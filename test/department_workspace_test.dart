import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aoos_workbench/app.dart';
import 'package:aoos_workbench/shared/localization/localization_service.dart';
import 'package:aoos_workbench/shared/services/markdown_preview_service.dart';
import 'package:aoos_workbench/shared/services/runtime_folder_service.dart';
import 'package:aoos_workbench/shared/widgets/board_workspace.dart';
import 'package:aoos_workbench/shared/widgets/department_workspace.dart';
import 'package:aoos_workbench/shared/widgets/markdown_view.dart';
import 'package:aoos_workbench/shared/widgets/workspace_tabs.dart';

/// Builds a real Runtime fixture on disk. Must be called inside
/// `tester.runAsync` because real file IO does not progress in the fake-async
/// test zone.
///
///  - Product has a Department START_HERE.md (the standard entry).
///  - Architecture has only a README.md (entry fallback).
///  - Product owns one Report so sidebar + preview stay wired.
Future<Directory> _makeFixture() async {
  final root = await Directory.systemTemp.createTemp('aoos_pr41_');
  Future<void> mk(String rel, String content) async {
    final file = File('${root.path}/$rel');
    await file.parent.create(recursive: true);
    await file.writeAsString(content);
  }

  await mk('START_HERE.md', '---\nObjectType: Runtime\nID: AOOS\n---\n');
  await mk('01_Governance/02_Board/BOD-001.md',
      '---\nObjectType: BOD\nID: BOD-001\n---\n# BOD-001\n');
  await mk('04_Workspace/Departments/Product/START_HERE.md',
      '# Product Start Here\n\nProduct workspace entry.\n');
  await mk('04_Workspace/Departments/Product/README.md', '# Product\n');
  await mk('04_Workspace/Departments/Product/Reports/PR1.md',
      '---\nObjectType: Report\nID: PR1\nDepartment: Product\n---\n# PR1\n');
  await mk('04_Workspace/Departments/Architecture/README.md',
      '# Architecture\n');
  return root;
}

/// Pumps the app on a desktop-size surface and lets the real file IO
/// (boot + Department entry reads) complete.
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

  // Let any pending file IO (workspace entry reads) complete and render.
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  });
  await tester.pump();
}

void main() {
  testWidgets('PR41: department workspace auto-loads START_HERE.md',
      (WidgetTester tester) async {
    late Directory root;
    await tester.runAsync(() async {
      root = await _makeFixture();
    });
    await _pumpApp(tester, root);

    // Clicking a department header opens its Department Workspace. Pump inside
    // the real-async zone so the entry file read can complete and render.
    await tester.tap(find.text('📦  Product'));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() async {
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 80));
        await tester.pump();
      });
    }
    await tester.pump();

    // The center switches to the Department Workspace surface.
    expect(find.byType(DepartmentWorkspace), findsOneWidget);

    // The entry section loads START_HERE.md as the entry document and shows
    // the file name in the header (scoped: the explorer also lists the file).
    expect(
      find.descendant(
        of: find.byType(DepartmentWorkspace),
        matching: find.text('START_HERE.md'),
      ),
      findsOneWidget,
    );

    // The START_HERE content is rendered (README is NOT used when the
    // standard START_HERE exists).
    final markdownView = tester.widget<MarkdownView>(
      find.descendant(
        of: find.byType(DepartmentWorkspace),
        matching: find.byType(MarkdownView),
      ),
    );
    expect(markdownView.text, contains('# Product Start Here'));
    expect(markdownView.text, contains('Product workspace entry.'));

    await tester.runAsync(() async {
      await root.delete(recursive: true);
    });
  });

  testWidgets('PR41: README.md is the fallback entry without START_HERE.md',
      (WidgetTester tester) async {
    late Directory root;
    await tester.runAsync(() async {
      root = await _makeFixture();
    });
    await _pumpApp(tester, root);

    await tester.tap(find.text('🏗  Architecture'));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() async {
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 80));
        await tester.pump();
      });
    }
    await tester.pump();

    expect(find.byType(DepartmentWorkspace), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(DepartmentWorkspace),
        matching: find.text('README.md'),
      ),
      findsOneWidget,
    );

    final markdownView = tester.widget<MarkdownView>(
      find.descendant(
        of: find.byType(DepartmentWorkspace),
        matching: find.byType(MarkdownView),
      ),
    );
    expect(markdownView.text, contains('# Architecture'));

    await tester.runAsync(() async {
      await root.delete(recursive: true);
    });
  });

  testWidgets(
      'PR41: Board workspace is unaffected and reports stay previewable',
      (WidgetTester tester) async {
    late Directory root;
    await tester.runAsync(() async {
      root = await _makeFixture();
    });
    await _pumpApp(tester, root);

    // The pinned Board tab is still the first tab and still active.
    expect(
      find.descendant(
        of: find.byType(WorkspaceTabBar),
        matching: find.text('Board'),
      ),
      findsOneWidget,
    );
    expect(find.byType(BoardWorkspace), findsOneWidget);

    // Open the Product Department Workspace.
    await tester.tap(find.text('📦  Product'));
    await tester.pump();
    expect(find.byType(DepartmentWorkspace), findsOneWidget);

    // The Board tab is still present next to the Department tab.
    expect(
      find.descendant(
        of: find.byType(WorkspaceTabBar),
        matching: find.text('Board'),
      ),
      findsOneWidget,
    );

    // Reports are still previewable on the right panel.
    await tester.runAsync(() async {
      await MarkdownPreviewService.instance.open(
        File('${root.path}/04_Workspace/Departments/Product/Reports/PR1.md'),
      );
    });
    await tester.pump();
    expect(find.textContaining('# PR1'), findsOneWidget);

    // Board workspace still renders after switching back.
    await tester.tap(
      find.descendant(
        of: find.byType(WorkspaceTabBar),
        matching: find.text('Board'),
      ),
    );
    await tester.pump();
    expect(find.byType(BoardWorkspace), findsOneWidget);

    await tester.runAsync(() async {
      await root.delete(recursive: true);
    });
  });
}
