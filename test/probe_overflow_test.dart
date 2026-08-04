import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aoos_workbench/app.dart';
import 'package:aoos_workbench/shared/localization/localization_service.dart';
import 'package:aoos_workbench/shared/services/runtime_folder_service.dart';

Future<Directory> _fixture(WidgetTester tester) async {
  late Directory root;
  await tester.runAsync(() async {
    root = await Directory.systemTemp.createTemp('aoos_probe_');
    Future<void> mk(String rel, String content) async {
      final file = File('${root.path}/$rel');
      await file.parent.create(recursive: true);
      await file.writeAsString(content);
    }

    await mk('START_HERE.md', '---\nObjectType: Runtime\nID: AOOS\n---\n');
    await mk('00_Core/README.md', '# Core\n');
    await mk('01_Governance/README.md', '# Governance\n');
    await mk('01_Governance/02_Board/BOD-001.md',
        '---\nObjectType: BOD\nID: BOD-001\n---\n# BOD-001\n');
    await mk('02_Objects/README.md', '# Objects\n');
    await mk('04_Workspace/README.md', '# Workspace\n');
    await mk('04_Workspace/Departments/Product/README.md', '# Product\n');
    await mk('04_Workspace/Departments/Product/Reports/PR38.md',
        '---\nObjectType: Report\nID: PR38\nDepartment: Product\n---\n# PR38\n');
  });
  return root;
}

void main() {
  testWidgets('probe: center conversation overflow at various sizes',
      (tester) async {
    final errors = <String>[];
    final oldHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      errors.add(details.exceptionAsString());
      debugPrint('[PROBE] $details');
    };
    addTearDown(() => FlutterError.onError = oldHandler);

    for (final size in const [Size(1920, 1008), Size(1280, 720), Size(1024, 768)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      await tester.runAsync(() => LocalizationService.instance.load('en_US'));

      final root = await _fixture(tester);
      addTearDown(() => root.deleteSync(recursive: true));
      RuntimeFolderService.instance.setRootForTest(root.path);

      await tester.pumpWidget(const AoosWorkbenchApp());
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      // Board tab (default): exercise the Board layout.
      errors.clear();
      await tester.pump(const Duration(milliseconds: 100));
      debugPrint('[PROBE] $size Board rendered, errors=${errors.length}');

      // Open the Product conversation.
      errors.clear();
      await tester.tap(find.text('PR38').first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      // Send three tasks to build up multiple report cards.
      for (var i = 0; i < 3; i++) {
        await tester.enterText(
            find.byType(TextField).first, 'Task number $i');
        await tester.pump();
        await tester.runAsync(() async {
          await tester.tap(find.byIcon(Icons.play_arrow));
          await Future<void>.delayed(const Duration(milliseconds: 2500));
        });
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      final overflow = errors.where((e) => e.contains('overflow')).toList();
      debugPrint(
          '[PROBE] $size conversation total errors=${errors.length} '
          'overflow=${overflow.length}');
      for (final e in overflow.take(5)) {
        debugPrint('[PROBE] $size OVERFLOW: $e');
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }
  });
}
