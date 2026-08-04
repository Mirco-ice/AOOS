import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:aoos_workbench/shared/services/native_runtime_service.dart';
import 'package:aoos_workbench/shared/services/runtime_folder_service.dart';
import 'package:aoos_workbench/shared/services/runtime_loader_service.dart';
import 'package:aoos_workbench/shared/services/runtime_settings_service.dart';

/// PR56: Native Runtime bootstrap, selection and repair.
///
/// Each test runs against an isolated temp AOOS root and an isolated settings
/// file, so no test touches the repository's real Runtime.
void main() {
  late Directory aoosRoot;
  late String settingsPath;

  Future<bool> exists(String rel) async {
    final f = File('${aoosRoot.path}/$rel');
    final d = Directory('${aoosRoot.path}/$rel');
    return f.existsSync() || d.existsSync();
  }

  setUp(() async {
    aoosRoot = await Directory.systemTemp.createTemp('aoos_pr56_');
    settingsPath = '${aoosRoot.path}/.aoos_runtime_test.json';
    NativeRuntimePaths.setAoosRootForTest(aoosRoot.path);
    RuntimeSettingsService.instance.settingsPathOverride = settingsPath;
    RuntimeSettingsService.instance.reset();
    RuntimeFolderService.instance.setRootForTest('');
  });

  tearDown(() async {
    try {
      await aoosRoot.delete(recursive: true);
    } catch (_) {}
  });

  Future<void> bootstrap() => NativeRuntimeService.instance.bootstrap();

  group('PR56 Native Runtime Bootstrap', () {
    test('creates the full Native Runtime structure on first launch', () async {
      expect(await exists('runtime'), isFalse);

      await bootstrap();

      // Runtime top-level folders.
      for (final folder in NativeRuntimeService.runtimeFolders) {
        expect(
          await exists('runtime/$folder'),
          isTrue,
          reason: 'missing runtime/$folder',
        );
      }
      // Root boot files.
      expect(await exists('runtime/README.md'), isTrue);
      expect(await exists('runtime/START_HERE.md'), isTrue);
      expect(await exists('runtime/00_Core/Runtime_Structure.md'), isTrue);

      // Every Department with its full workspace.
      for (final dept in NativeRuntimeService.departments) {
        final base = 'runtime/04_Workspace/Departments/$dept';
        expect(await exists(base), isTrue, reason: 'missing $base');
        expect(await exists('$base/README.md'), isTrue);
        expect(await exists('$base/START_HERE.md'), isTrue);
        for (final folder in NativeRuntimeService.departmentWorkspaceFolders) {
          expect(await exists('$base/$folder'), isTrue, reason: 'missing $base/$folder');
        }
        expect(await exists('$base/Reports'), isTrue);
        expect(await exists('$base/Reports/README.md'), isTrue);
      }
    });

    test('auto-selects the Native Runtime without any user action', () async {
      await bootstrap();

      expect(RuntimeFolderService.instance.runtimeRoot, '${aoosRoot.path}/runtime');
      expect(RuntimeLoaderService.instance.status, RuntimeLoadStatus.loaded);
    });

    test('persists the selection so a restart keeps the Runtime', () async {
      await bootstrap();
      final saved = RuntimeSettingsService.instance.runtimeRoot;
      expect(saved, '${aoosRoot.path}/runtime');

      // Simulate a restart: reset in-memory state, run bootstrap again.
      RuntimeFolderService.instance.setRootForTest('');
      RuntimeSettingsService.instance.reset();
      await bootstrap();

      expect(RuntimeFolderService.instance.runtimeRoot, '${aoosRoot.path}/runtime');
    });

    test('uses a previously selected external Runtime and keeps the native one',
        () async {
      // User had selected another Runtime before this launch.
      final external = await Directory.systemTemp.createTemp('aoos_pr56_ext_');
      await Directory('${external.path}/04_Workspace/Departments').create(
        recursive: true,
      );
      await File('${external.path}/START_HERE.md').writeAsString(
        '# External START_HERE\n',
      );
      await File('${external.path}/README.md').writeAsString('# External\n');
      await RuntimeSettingsService.instance.save(external.path);

      await bootstrap();

      expect(
        RuntimeFolderService.instance.runtimeRoot,
        external.path,
      );
      expect(RuntimeLoaderService.instance.status, RuntimeLoadStatus.loaded);
      // Native Runtime is preserved but unused.
      expect(await exists('runtime'), isFalse);

      await external.delete(recursive: true);
    });

    test('switching back to no selection falls back to the Native Runtime',
        () async {
      await bootstrap();
      RuntimeSettingsService.instance.reset();
      await RuntimeSettingsService.instance.save('${aoosRoot.path}/missing');

      // Non-existent saved selection must not be loaded.
      await bootstrap();
      expect(
        RuntimeFolderService.instance.runtimeRoot,
        '${aoosRoot.path}/runtime',
      );
    });
  });

  group('PR56 Runtime Repair', () {
    test('repairs missing runtime and department infrastructure', () async {
      await bootstrap();

      // Remove infrastructure on purpose.
      await Directory('${aoosRoot.path}/runtime/03_Knowledge').delete(
        recursive: true,
      );
      await Directory('${aoosRoot.path}/runtime/04_Workspace/Departments/Product')
          .delete(recursive: true);
      await File('${aoosRoot.path}/runtime/START_HERE.md').delete();

      await NativeRuntimeService.instance.repair('${aoosRoot.path}/runtime');

      expect(await exists('runtime/03_Knowledge'), isTrue);
      expect(await exists('runtime/START_HERE.md'), isTrue);
      final product = 'runtime/04_Workspace/Departments/Product';
      expect(await exists(product), isTrue);
      expect(await exists('$product/Reports/README.md'), isTrue);
    });

    test('repair never overwrites existing user content', () async {
      await bootstrap();

      final readme = File('${aoosRoot.path}/runtime/04_Workspace/Departments/Product/README.md');
      await readme.writeAsString('# Product — custom user content\n');

      await NativeRuntimeService.instance.repair('${aoosRoot.path}/runtime');

      expect(
        readme.readAsStringSync(),
        '# Product — custom user content\n',
        reason: 'repair must never overwrite existing files',
      );
    });
  });
}
