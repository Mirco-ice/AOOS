import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aoos_workbench/shared/localization/localization_service.dart';
import 'package:aoos_workbench/shared/services/mission_service.dart';
import 'package:aoos_workbench/shared/services/runtime_folder_service.dart';
import 'package:aoos_workbench/shared/widgets/board_workspace.dart';

void main() {
  testWidgets('probe: Board overflow with missions/BOD at window sizes',
      (tester) async {
    final errors = <String>[];
    final oldHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      errors.add(details.exceptionAsString());
      debugPrint('[BOARD-PROBE] $details');
    };
    addTearDown(() => FlutterError.onError = oldHandler);

    await tester.runAsync(() => LocalizationService.instance.load('en_US'));

    late Directory root;
    await tester.runAsync(() async {
      root = await Directory.systemTemp.createTemp('aoos_board_probe_');
      Future<void> mk(String rel, String content) async {
        final file = File('${root.path}/$rel');
        await file.parent.create(recursive: true);
        await file.writeAsString(content);
      }

      await mk('04_Workspace/Departments/Product/README.md', '# Product\n');
      await mk('04_Workspace/Departments/Architecture/README.md',
          '# Architecture\n');
    });
    addTearDown(() => root.deleteSync(recursive: true));
    RuntimeFolderService.instance.setRootForTest(root.path);

    for (final size in const [Size(1920, 1008), Size(1280, 720), Size(1024, 768)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      errors.clear();

      // Populate missions like a real session would.
      MissionService.instance.createMission(
        title: 'BOD-00001',
        description: 'Ship the MVP this quarter.',
        department: 'Product',
        priority: 'high',
      );
      MissionService.instance.createMission(
        title: 'BOD-00002',
        description: 'Harden the deployment pipeline.',
        department: 'Architecture',
        priority: 'normal',
      );

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: BoardWorkspace(onOpenDepartment: (_) {}),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      final overflow = errors.where((e) => e.contains('overflowed')).toList();
      debugPrint('[BOARD-PROBE] $size errors=${errors.length} '
          'overflow=${overflow.length}');
      for (final e in overflow.take(3)) {
        final m = RegExp(
          r'overflowed by ([\d.]+) (pixels|LogicalPixels).*?',
          dotAll: true,
        ).firstMatch(e);
        debugPrint('[BOARD-PROBE] $size -> ${m?.group(1) ?? e}');
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }
  });
}
