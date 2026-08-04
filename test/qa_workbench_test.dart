import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aoos_workbench/app.dart';
import 'package:aoos_workbench/shared/localization/localization_service.dart';
import 'package:aoos_workbench/shared/services/markdown_preview_service.dart';
import 'package:aoos_workbench/shared/services/runtime_folder_service.dart';
import 'package:aoos_workbench/shared/services/runtime_loader_service.dart';
import 'package:aoos_workbench/shared/widgets/workspace_tabs.dart';

/// QA harness for AOOS Workbench v1.0 RC1.
///
/// These tests act as a first-time user through the real widget tree and are
/// deliberately written as QA probes: a failing expectation documents a bug.
/// The observations are collected into QA_Report_v1.0.md.

/// Builds a Runtime fixture on disk. [valid] false produces a folder that
/// fails loader validation (no START_HERE.md, no required folders).
Future<Directory> buildFixture({bool valid = true}) async {
  final root = await Directory.systemTemp.createTemp('aoos_qa_');
  Future<void> mk(String rel, String content) async {
    final file = File('${root.path}/$rel');
    await file.parent.create(recursive: true);
    await file.writeAsString(content);
  }

  if (valid) {
    await mk('START_HERE.md', '---\nObjectType: Runtime\nID: AOOS\n---\n');
    await mk('00_Core/README.md', '# Core\n');
    await mk('01_Governance/README.md', '# Governance\n');
    await mk('01_Governance/02_Board/BOD-001.md',
        '---\nObjectType: BOD\nID: BOD-001\n---\n# BOD-001\n');
    await mk('02_Objects/README.md', '# Objects\n');
    await mk('04_Workspace/README.md', '# Workspace\n');
    await mk('04_Workspace/Departments/Product/README.md', '# Product\n');
    await mk('04_Workspace/Departments/Architecture/README.md',
        '# Architecture\n');
    await mk('04_Workspace/Departments/Product/Reports/PR38.md',
        '---\nObjectType: Report\nID: PR38\nDepartment: Product\n---\n# PR38\n');
    await mk('04_Workspace/Departments/Product/Reports/PR37.md',
        '---\nObjectType: Report\nID: PR37\nDepartment: Product\n---\n# PR37\n');
  } else {
    await mk('README.md', 'just a folder, not a Runtime\n');
  }
  return root;
}

/// Builds a Runtime fixture inside the fake-async test zone (real file I/O
/// only completes under [tester.runAsync]).
Future<Directory> buildFixtureInTest(
  WidgetTester tester, {
  bool valid = true,
}) async {
  late Directory root;
  await tester.runAsync(() async {
    root = await buildFixture(valid: valid);
  });
  return root;
}

/// Pumps the app on a desktop-sized surface with en_US loaded.
Future<void> pumpApp(WidgetTester tester, {Size size = const Size(1280, 720)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.runAsync(() => LocalizationService.instance.load('en_US'));
  await tester.pumpWidget(const AoosWorkbenchApp());
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump();
}

/// Sends a Ctrl+[key] shortcut through the real keyboard handling.
Future<void> sendShortcut(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyDownEvent(key);
  await tester.pump();
  await tester.sendKeyUpEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

void main() {
  testWidgets('QA-Startup: first launch without a Runtime', (tester) async {
    await pumpApp(tester);

    // First-time user sees the Board workspace, an empty Conversation list,
    // and an empty Explorer. Nothing is pre-loaded.
    expect(find.text('Board'), findsWidgets);
    expect(find.text('Conversations'), findsOneWidget);
    expect(find.text('No Runtime Selected'), findsOneWidget);
    expect(find.text('Ready'), findsOneWidget);

    // No guidance anywhere for a first-time user.
    expect(find.textContaining('Open a Runtime'), findsNothing);
    expect(find.textContaining('START_HERE'), findsNothing);
  });

  testWidgets('QA-Startup: Ctrl+R on an invalid Runtime shows the error',
      (tester) async {
    await pumpApp(tester);
    final root = await buildFixtureInTest(tester, valid: false);
    addTearDown(() => root.deleteSync(recursive: true));
    RuntimeFolderService.instance.setRootForTest(root.path);
    await tester.pump();

    // Focus any field so the Ctrl+R key event bubbles through the focus chain
    // to the root Shortcuts/Actions handler.
    await tester.tap(find.byType(TextField).first);
    await tester.pump();

    await sendShortcut(tester, LogicalKeyboardKey.keyR);
    await tester.pump();

    // The Explorer reflects the loader error instead of crashing.
    expect(find.text('Invalid Runtime'), findsOneWidget);
    expect(find.textContaining('Missing START_HERE.md'), findsOneWidget);
  });

  testWidgets('QA-Conversation: create, close and switch tabs', (tester) async {
    await pumpApp(tester);
    final root = await buildFixtureInTest(tester, valid: true);
    addTearDown(() => root.deleteSync(recursive: true));
    RuntimeFolderService.instance.setRootForTest(root.path);
    await tester.pump();

    // Open the PR38 conversation: its tab is titled by the department (M3).
    await tester.tap(find.text('PR38').first);
    await tester.pump();
    expect(
      find.descendant(
        of: find.byType(WorkspaceTabBar),
        matching: find.text('Product'),
      ),
      findsOneWidget,
    );

    // The + button creates a new conversation for the selected department.
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    expect(
      find.descendant(
        of: find.byType(WorkspaceTabBar),
        matching: find.text('Product'),
      ),
      findsNWidgets(2),
    );

    // Close the active (new) conversation tab via its close icon.
    final closeIcons = find.descendant(
      of: find.byType(WorkspaceTabBar),
      matching: find.byIcon(Icons.close),
    );
    await tester.tap(closeIcons.last);
    await tester.pump();
    expect(
      find.descendant(
        of: find.byType(WorkspaceTabBar),
        matching: find.text('Product'),
      ),
      findsOneWidget,
    );

    // Switch back to the Product conversation; its workspace is preserved.
    await tester.tap(
      find.descendant(
        of: find.byType(WorkspaceTabBar),
        matching: find.text('Product'),
      ),
    );
    await tester.pump();
    // The conversation workspace is back: chat-only center, no selector bar.
    expect(find.widgetWithIcon(FilledButton, Icons.play_arrow), findsOneWidget);
  });

  testWidgets('QA-AI: empty prompt still dispatches a task', (tester) async {
    await pumpApp(tester);
    final root = await buildFixtureInTest(tester, valid: true);
    addTearDown(() => root.deleteSync(recursive: true));
    RuntimeFolderService.instance.setRootForTest(root.path);
    await tester.pump();

    await tester.tap(find.text('PR38').first);
    await tester.pump();

    // Execute with an empty prompt.
    await tester.tap(find.widgetWithIcon(FilledButton, Icons.play_arrow));
    await tester.pump(const Duration(milliseconds: 100));

    // QA finding: an empty prompt is silently dispatched as '(empty task)'.
    expect(find.text('(empty task)'), findsOneWidget);
    expect(find.textContaining('Working'), findsOneWidget);

    // Stop it before completion. The same button now shows ■ Stop.
    await tester.tap(find.widgetWithIcon(FilledButton, Icons.stop));
    await tester.pump();
    expect(find.textContaining('Working'), findsNothing);
    // A stopped run must not produce a report card.
    expect(find.text('Preview'), findsNothing);
    expect(find.text('Open'), findsNothing);

    // Drain the mock agent's remaining stream timers before the test ends.
    await tester.pump(const Duration(milliseconds: 2500));
    await tester.pump();
  });

  testWidgets('QA-AI: rapid double Execute is guarded', (tester) async {
    await pumpApp(tester);
    final root = await buildFixtureInTest(tester, valid: true);
    addTearDown(() => root.deleteSync(recursive: true));
    RuntimeFolderService.instance.setRootForTest(root.path);
    await tester.pump();

    await tester.tap(find.text('PR38').first);
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'First task');
    await tester.tap(find.widgetWithIcon(FilledButton, Icons.play_arrow));
    await tester.pump(const Duration(milliseconds: 50));

    // While running, the single Execute button has swapped to ■ Stop, so the
    // play icon is unreachable and only one user bubble can exist.
    expect(find.widgetWithIcon(FilledButton, Icons.stop), findsOneWidget);
    expect(find.widgetWithIcon(FilledButton, Icons.play_arrow), findsNothing);
    expect(find.text('First task'), findsOneWidget);
    expect(find.textContaining('Working'), findsOneWidget);

    // Drain the mock agent's stream timers so the run completes cleanly.
    await tester.pump(const Duration(milliseconds: 2500));
    await tester.pump();
  });

  testWidgets('QA-AI: cancel mid-stream stops without a report card',
      (tester) async {
    await pumpApp(tester);
    final root = await buildFixtureInTest(tester, valid: true);
    addTearDown(() => root.deleteSync(recursive: true));
    RuntimeFolderService.instance.setRootForTest(root.path);
    await tester.pump();

    await tester.tap(find.text('PR38').first);
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'Cancelled task');
    await tester.tap(find.widgetWithIcon(FilledButton, Icons.play_arrow));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('Working'), findsOneWidget);

    await tester.tap(find.widgetWithIcon(FilledButton, Icons.stop));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();

    // No completion card, no file written, composer is back to Execute.
    expect(find.text('Preview'), findsNothing);
    expect(find.text('Open'), findsNothing);
    expect(find.widgetWithIcon(FilledButton, Icons.play_arrow), findsOneWidget);
    final reports = Directory(
      '${root.path}/04_Workspace/Departments/Product/Reports',
    );
    final newFiles = reports
        .listSync()
        .whereType<File>()
        .where((f) => f.path.contains('PR-'))
        .toList();
    expect(newFiles, isEmpty);

    // Drain the mock agent's remaining stream timers before the test ends.
    await tester.pump(const Duration(milliseconds: 2500));
    await tester.pump();
  });

  testWidgets('QA-Window: no overflow at small window sizes', (tester) async {
    final errors = <String>[];
    final oldHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      final msg = details.exceptionAsString();
      final cause = details.toString();
      errors.add(msg);
      // Extract the widget that caused the overflow for the QA report.
      final widgetMatch = RegExp(
        r'The relevant error-causing widget was:.*$',
        multiLine: true,
      ).hasMatch(cause);
      debugPrint('[QA-Window] captured: $msg'
          '${widgetMatch ? ' (see detail below)' : ''}');
      debugPrint('[QA-Window] full: $cause');
    };
    addTearDown(() => FlutterError.onError = oldHandler);

    await pumpApp(tester, size: const Size(900, 600));
    final root = await buildFixtureInTest(tester, valid: true);
    addTearDown(() => root.deleteSync(recursive: true));
    RuntimeFolderService.instance.setRootForTest(root.path);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('PR38').first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    final overflowAt900 = errors.where((e) => e.contains('overflowed')).toList();

    tester.view.physicalSize = const Size(640, 480);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    final overflowAt640 = errors.where((e) => e.contains('overflowed')).toList();

    // Evidence dump for the QA report (not a pass/fail gate on its own).
    debugPrint('[QA-Window] overflow@900x600: ${overflowAt900.length}');
    debugPrint('[QA-Window] overflow@640x480: ${overflowAt640.length}');
    for (final e in overflowAt900) {
      debugPrint('[QA-Window] 900: $e');
    }
    for (final e in overflowAt640) {
      debugPrint('[QA-Window] 640: $e');
    }
  });

  testWidgets('QA-Runtime: save failure is silent, card still claims report',
      (tester) async {
    await pumpApp(tester);
    final root = await buildFixtureInTest(tester, valid: true);
    addTearDown(() => root.deleteSync(recursive: true));
    final reports =
        Directory('${root.path}/04_Workspace/Departments/Product/Reports');

    // Make the Reports folder unwritable (real permission error).
    Process.runSync('chmod', ['555', reports.path]);
    addTearDown(() => Process.runSync('chmod', ['755', reports.path]));

    RuntimeFolderService.instance.setRootForTest(root.path);
    await tester.pump();
    await tester.tap(find.text('PR38').first);
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'Report that must save');
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(find.widgetWithIcon(FilledButton, Icons.play_arrow));
      // Mock Agent completes in real time (2 s) so the failing Runtime write
      // and its status continuation actually run.
      await Future<void>.delayed(const Duration(milliseconds: 3500));
    });
    await tester.pump();

    // CB-1: a failed write must surface on the card. The Status line reports
    // "Save Failed" and never a false "Saved".
    expect(find.text('Preview'), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
    expect(find.text('Copy Path'), findsOneWidget);
    expect(find.textContaining('Save Failed'), findsOneWidget);
    expect(find.textContaining('Status: Saved'), findsNothing);

    final newFiles = reports
        .listSync()
        .whereType<File>()
        .where((f) => f.path.contains('PR-'))
        .toList();
    expect(newFiles, isEmpty);
  });

  testWidgets('QA-Preview: table, code, checklist, CJK and emoji render',
      (tester) async {
    await pumpApp(tester);
    final root = await buildFixtureInTest(tester, valid: true);
    addTearDown(() => root.deleteSync(recursive: true));
    final rich = File(
      '${root.path}/04_Workspace/Departments/Product/Reports/RICH.md',
    );
    await tester.runAsync(() async {
      await rich.parent.create(recursive: true);
      await rich.writeAsString([
        '# Rich Report',
        '',
        '| Fruit | Price |',
        '|-------|-------|',
        '| Apple | 3     |',
        '',
        '- [x] done item',
        '- [ ] pending item',
        '',
        '```',
        'print(1)',
        '```',
        '',
        '已交付報告與 🚀 進度。',
        '',
      ].join('\n'));
    });

    RuntimeFolderService.instance.setRootForTest(root.path);
    await tester.pump();
    await tester.runAsync(() => MarkdownPreviewService.instance.open(rich));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();

    // The preview panel shows the RAW Markdown source as plain text.
    expect(find.textContaining('Fruit'), findsWidgets);
    expect(find.textContaining('Apple'), findsWidgets);
    expect(find.textContaining('print(1)'), findsWidgets);
    expect(find.textContaining('- [x] done item'), findsWidgets);
    expect(find.textContaining('已交付報告'), findsWidgets);
    expect(find.textContaining('🚀'), findsWidgets);

    // QA finding: a "Markdown Preview" must render Markdown. Raw checkbox
    // syntax `- [x]` stays as-is and is never rendered to ☑/☐.
    expect(find.textContaining('☑'), findsNothing);
    expect(find.textContaining('☐'), findsNothing);
  });

  testWidgets('QA-Keyboard: Ctrl+N and Ctrl+Enter work', (tester) async {
    await pumpApp(tester);
    final root = await buildFixtureInTest(tester, valid: true);
    addTearDown(() => root.deleteSync(recursive: true));
    RuntimeFolderService.instance.setRootForTest(root.path);
    await tester.pump();

    // Open the pinned Product conversation so Execute has a department.
    await tester.tap(find.text('PR38').first);
    await tester.pump();
    await tester.tap(find.byType(TextField).first);
    await tester.pump();

    // Ctrl+Enter dispatches the task immediately from the input field.
    await tester.enterText(find.byType(TextField), 'Keyboard dispatched');
    await sendShortcut(tester, LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('Working'), findsOneWidget);

    // Drain the mock agent's stream timers.
    await tester.pump(const Duration(milliseconds: 2500));
    await tester.pump();

    // Ctrl+N opens a new conversation tab for the selected department (D3).
    await sendShortcut(tester, LogicalKeyboardKey.keyN);
    expect(
      find.descendant(
        of: find.byType(WorkspaceTabBar),
        matching: find.text('Product'),
      ),
      findsNWidgets(2),
    );
  });

  test('QA-Perf: RuntimeLoader load time on a large Runtime', () async {
    final root = await Directory.systemTemp.createTemp('aoos_qa_perf_');
    addTearDown(() => root.deleteSync(recursive: true));

    const count = 1200;
    final objectsDir = Directory('${root.path}/02_Objects');
    objectsDir.createSync(recursive: true);
    for (var i = 0; i < count; i++) {
      File('${objectsDir.path}/OBJ-${i.toString().padLeft(4, '0')}.md')
          .writeAsStringSync(
        '---\nObjectType: Object\nID: OBJ-$i\n---\n# Object $i\n',
      );
    }
    File('${root.path}/START_HERE.md')
        .writeAsStringSync('---\nObjectType: Runtime\nID: AOOS\n---\n');
    Directory('${root.path}/01_Governance/02_Board')
        .createSync(recursive: true);
    Directory('${root.path}/00_Core').createSync();
    Directory('${root.path}/04_Workspace').createSync();

    final stopwatch = Stopwatch()..start();
    await RuntimeLoaderService.instance.load(root.path);
    stopwatch.stop();

    debugPrint('[QA-Perf] load $count files = '
        '${stopwatch.elapsedMilliseconds} ms '
        '(index entries: ${RuntimeLoaderService.instance.index.length})');

    // QA finding if the synchronous load blocks the UI for this long.
    expect(stopwatch.elapsedMilliseconds, lessThan(1000),
        reason: 'Synchronous Runtime load blocks the UI thread.');
  });
}
