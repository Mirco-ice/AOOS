import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Persists the user's Runtime selection across restarts (PR56).
///
/// The selected Runtime root is stored in a small JSON settings file next to
/// the app. On startup the [RuntimeSettingsService] restores the selection so
/// AOOS loads the same Runtime it loaded last time, or the Native Runtime when
/// nothing was ever selected.
///
/// The settings file only holds the last selected Runtime root. No Runtime
/// content is ever stored here: the Runtime itself stays on disk untouched.
class RuntimeSettingsService extends ChangeNotifier {
  RuntimeSettingsService._();

  static final RuntimeSettingsService instance = RuntimeSettingsService._();

  static const String _fileName = '.aoos_runtime.json';
  static const String _key = 'runtimeRoot';

  String? _rootPath;

  /// The last selected Runtime root, or null when nothing was selected yet.
  String? get runtimeRoot => _rootPath;

  /// Test-only override of the settings file location.
  @visibleForTesting
  String settingsPathOverride = '';

  /// The settings file path: alongside the AOOS root by default.
  String get settingsPath {
    if (settingsPathOverride.isNotEmpty) return settingsPathOverride;
    return '${NativeRuntimePaths.aoosRoot}/$_fileName';
  }

  /// Restores the persisted selection (if any) from disk.
  Future<void> load() async {
    final file = File(settingsPath);
    if (!file.existsSync()) return;
    try {
      final data = jsonDecode(await file.readAsString());
      if (data is Map<String, dynamic> && data[_key] is String) {
        _rootPath = data[_key] as String;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('[RuntimeSettings] Failed to read $settingsPath: $e');
    }
  }

  /// Persists [root] as the last selected Runtime root.
  Future<void> save(String root) async {
    _rootPath = root;
    notifyListeners();
    try {
      final file = File(settingsPath);
      await file.parent.create(recursive: true);
      await file.writeAsString(
        const JsonEncoder.withIndent('  ').convert({_key: root}),
        flush: true,
      );
    } catch (e) {
      debugPrint('[RuntimeSettings] Failed to write $settingsPath: $e');
    }
  }

  /// Forgets the persisted selection. Test-only.
  @visibleForTesting
  void reset() {
    _rootPath = null;
    notifyListeners();
  }
}

/// Resolves the AOOS application root and the Native Runtime location.
///
/// The Native Runtime ships with AOOS under `runtime/` next to the app root.
/// Defaults to the current working directory (the AOOS repository root when
/// launched from the repo); overridable for tests.
class NativeRuntimePaths {
  NativeRuntimePaths._();

  static const String nativeFolder = 'runtime';

  static String _aoosRoot = '';

  /// Test-only override of the AOOS root.
  static void setAoosRootForTest(String root) => _aoosRoot = root;

  /// The AOOS application root.
  static String get aoosRoot {
    if (_aoosRoot.isNotEmpty) return _aoosRoot;
    return Directory.current.path;
  }

  /// The Native Runtime root shipped with AOOS: `<aoosRoot>/runtime`.
  static String get nativeRuntimeRoot => '$aoosRoot/$nativeFolder';
}
