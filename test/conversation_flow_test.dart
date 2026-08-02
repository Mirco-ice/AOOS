import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aoos_workbench/app.dart';
import 'package:aoos_workbench/shared/localization/localization_service.dart';
import 'package:aoos_workbench/shared/services/markdown_preview_service.dart';
import 'package:aoos_workbench/shared/services/runtime_folder_service.dart';
import 'package:aoos_workbench/shared/widgets/workspace_tabs.dart';

void main() {
  testWidgets('PR39 conversation-first flow', (WidgetTester tester) async {
    // Desktop-size surface so the WorkspacePanel never overflows (the real
    // app runs on a desktop window, not a 800x600 phone surface).
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // Localization must be loaded inside runAsync.
    await tester.runAsync(() async {
      await LocalizationService.instance.load('en_US');
    });

    // Build a real Runtime fixture on disk.
    late Directory root;
    await tester.runAsync(() async {
      root = await Directory.systemTemp.createTemp('aoos_pr39_');
      Future<void> mk(String rel, String content) async {
        final file = File('${root.path}/$rel');
        await file.parent.create(recursive: true);
        await file.writeAsString(content);
      }
      await mk('START_HERE.md', '---\nObjectType: Runtime\nID: AOOS\n---\n');
      await mk('04_Workspace/Departments/Product/README.md', '# Product\n');
      await mk('04_Workspace/Departments/Architecture/README.md',
          '# Architecture\n');
      await mk('04_Workspace/Departments/Product/Reports/PR38.md',
          '---\nObjectType: Report\nID: PR38\nDepartment: Product\n---\n# PR38\n');
      await mk('04_Workspace/Departments/Product/Reports/PR37.md',
          '---\nObjectType: Report\nID: PR37\nDepartment: Product\n---\n# PR37\n');
      await mk('01_Governance/02_Board/BOD-001.md',
          '---\nObjectType: BOD\nID: BOD-001\n---\n# BOD-001\n');
    });

    RuntimeFolderService.instance.setRootForTest(root.path);

    await tester.pumpWidget(const AoosWorkbenchApp());
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();

    // Left sidebar groups conversations by department.
    expect(find.text('Conversations'), findsOneWidget);
    expect(find.textContaining('Product'), findsWidgets);
    expect(find.textContaining('Architecture'), findsWidgets);

    // 1) Click Product -> select PR38 -> center switches to Conversation tab.
    await tester.tap(find.text('PR38'));
    await tester.pump();

    // A conversation tab opens with the panel pinned to Product. The center
    // is now a chat-only workspace (no mission card / selector bar).
    expect(find.text('PR38'), findsWidgets);
    expect(find.widgetWithIcon(FilledButton, Icons.play_arrow), findsOneWidget);

    // Execute a demo run. The whole execution runs in REAL time inside
    // runAsync so the Mock Agent's timers AND the background Runtime write
    // (and its status continuation) actually complete: fake-async timers
    // never deliver the async write's continuation.
    await tester.enterText(find.byType(TextField), 'Build the demo');
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(find.byIcon(Icons.play_arrow));
      // Mock Agent: 5 steps x 400 ms = 2 s, plus the file write.
      await Future<void>.delayed(const Duration(milliseconds: 3500));
    });
    await tester.pump();
    expect(find.textContaining('Working'), findsNothing);

    // The completed run becomes a chat bubble with a report attachment card.
    // The Markdown body itself is never rendered inside the conversation.
    expect(find.text('Preview'), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
    expect(find.text('Copy Path'), findsOneWidget);

    // Auto-save: the completed run is written back to the Runtime Reports
    // folder and the sidebar picks it up.
    final reportsDir = Directory(
      '${root.path}/04_Workspace/Departments/Product/Reports',
    );
    final reportFiles = reportsDir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.md') && f.path.contains('PR-'))
        .toList();
    expect(reportFiles, isNotEmpty);

    // The card confirms the report was persisted to the Runtime.
    expect(find.text('Status: Saved'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Recent', skipOffstage: false), findsOneWidget);

    // 2) The "+" button opens a new conversation tab for the currently
    // selected Product department (D3) — a second Product conversation tab.
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    expect(
      find.descendant(
        of: find.byType(WorkspaceTabBar),
        matching: find.text('Product'),
      ),
      findsNWidgets(2),
    );

    // 3) Single-click README.md in the explorer previews on the right.
    await tester.runAsync(() async {
      await MarkdownPreviewService.instance.open(
        File('${root.path}/04_Workspace/Departments/Product/README.md'),
      );
    });
    await tester.pump();
    expect(find.textContaining('# Product'), findsOneWidget);

    // 4) Double-click README opens a new document tab.
    await tester.runAsync(() async {
      final file =
          File('${root.path}/04_Workspace/Departments/Product/README.md');
      RuntimeFolderService.instance.selectFile(file);
    });
    await tester.pump();
    expect(find.text('README.md'), findsWidgets);

    // 5) Return to the PR38 tab: the conversation is preserved.
    await tester.tap(find.text('PR38').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    // The tab switched back to the pinned Product conversation and the
    // earlier run is still there as a report attachment card.
    expect(find.text('Product'), findsWidgets);
    expect(
      find.text('Preview', skipOffstage: false),
      findsWidgets,
    );
    expect(
      find.text('Open', skipOffstage: false),
      findsWidgets,
    );

    await tester.runAsync(() async {
      await root.delete(recursive: true);
    });
  });
}
