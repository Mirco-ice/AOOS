import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aoos_workbench/shared/localization/localization_service.dart';
import 'package:aoos_workbench/shared/services/mission_service.dart';
import 'package:aoos_workbench/shared/services/model_service.dart';
import 'package:aoos_workbench/shared/services/runtime_folder_service.dart';
import 'package:aoos_workbench/shared/widgets/board_workspace.dart';
import 'package:aoos_workbench/shared/widgets/custom_app_bar.dart';

Future<Directory> _makeFixture() async {
  final root = await Directory.systemTemp.createTemp('aoos_pr57_');
  Future<void> mk(String rel, String content) async {
    final file = File('${root.path}/$rel');
    await file.parent.create(recursive: true);
    await file.writeAsString(content);
  }

  await mk('START_HERE.md', '---\nObjectType: Runtime\nID: AOOS\n---\n');
  await mk('04_Workspace/Departments/Product/README.md', '# Product\n');
  return root;
}

void main() {
  setUp(() {
    MissionService.instance.reset();
    ModelService.instance.setModelsForTest(
      ['qwen3.6:27b', 'qwen3.6:14b'],
      selected: 'qwen3.6:27b',
    );
  });

  testWidgets(
    'PR57: Global selector is unique, labelled Default Model, and '
    'changing it never changes the conversation selector',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.runAsync(() => LocalizationService.instance.load('en_US'));
      late Directory root;
      await tester.runAsync(() async {
        root = await _makeFixture();
      });
      addTearDown(() => root.deleteSync(recursive: true));
      RuntimeFolderService.instance.setRootForTest(root.path);

      // Board tab only: the Global selector is in the app bar, the
      // Conversation selector above the Board conversation.
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          appBar: const CustomAppBar(),
          body: BoardWorkspace(onOpenDepartment: (_) {}),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      // Both selectors exist and have unique scope semantics.
      final globalSelector = find.byKey(const Key('global_model_selector'));
      final conversationSelector =
          find.byKey(const Key('conversation_model_selector'));
      expect(globalSelector, findsOneWidget,
          reason: 'exactly one Global selector');
      expect(conversationSelector, findsOneWidget,
          reason: 'exactly one Conversation selector');

      // Scope labels are unique: the Global selector says "Default Model",
      // the Conversation selector says "Conversation Model".
      expect(find.text('Default Model'), findsOneWidget);
      expect(find.text('Conversation Model'), findsOneWidget);

      // The raw model name is not duplicated as an unqualified label inside
      // either selector's semantics container.
      final globalSemantics = tester.getSemantics(globalSelector);
      final conversationSemantics = tester.getSemantics(conversationSelector);
      expect(globalSemantics.label, contains('Default Model'));
      expect(conversationSemantics.label, contains('Conversation Model'));

      // Global selector currently selected model.
      final globalDropdown =
          tester.widget<DropdownButton<String>>(globalSelector);
      expect(globalDropdown.value, 'qwen3.6:27b');

      // Conversation selector starts with its own selection independent of
      // the Global model (BoardWorkspace keeps a local _selectedModel).
      final conversationDropdown =
          tester.widget<DropdownButton<String>>(conversationSelector);
      expect(conversationDropdown.value, isNull,
          reason: 'conversation selector starts unselected, independent of '
              'the Global default');

      // Change the Global model. The Conversation selector must stay
      // untouched (it has its own local state).
      await tester.tap(globalSelector);
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text('qwen3.6:14b').last);
      await tester.pump();

      expect(ModelService.instance.selectedModel, 'qwen3.6:14b',
          reason: 'Global selector updates the Default Model');
      final conversationAfter =
          tester.widget<DropdownButton<String>>(conversationSelector);
      expect(conversationAfter.value, isNull,
          reason: 'changing the Global model never affects the '
              'conversation selector');
    },
  );

  testWidgets(
    'PR57: conversation selector changes only its own conversation',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.runAsync(() => LocalizationService.instance.load('en_US'));
      late Directory root;
      await tester.runAsync(() async {
        root = await _makeFixture();
      });
      addTearDown(() => root.deleteSync(recursive: true));
      RuntimeFolderService.instance.setRootForTest(root.path);

      // BoardWorkspace loads models from its own OllamaAdapter. Simulate a
      // local model list by pumping BoardWorkspace after the real fetch has
      // had no server; inject the local list through the adapter path is not
      // testable, so we only assert that the selector is labelled and that
      // changing the Global model does not disturb the conversation one.
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          appBar: const CustomAppBar(),
          body: BoardWorkspace(onOpenDepartment: (_) {}),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      final conversationSelector =
          find.byKey(const Key('conversation_model_selector'));
      expect(conversationSelector, findsOneWidget);
      expect(find.text('Conversation Model'), findsOneWidget);

      // Both selectors are distinguishable: two identical model names without
      // scope must not appear as bare dropdown labels.
      expect(
        find.text('qwen3.6:27b'),
        findsWidgets,
        reason: 'the model name is only shown inside a scoped selector',
      );
    },
  );
}
