import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

/// Session-local language service.
///
/// The default language is Traditional Chinese. Loading the bundled JSON
/// asset for the selected language is async; [load] is called from the
/// app entrypoint before the first frame. Until the asset is loaded the
/// default (Chinese) strings are used.
class LocalizationService extends ChangeNotifier {
  LocalizationService._();

  static final LocalizationService instance = LocalizationService._();

  static const String defaultLanguage = 'zh_TW';

  static const List<String> availableLanguages = ['zh_TW', 'en_US'];

  /// Native display names shown in the language selector.
  static const Map<String, String> languageNames = {
    'zh_TW': '繁體中文',
    'en_US': 'English',
  };

  Map<String, String> _strings = const {};

  String _currentLanguage = defaultLanguage;

  bool _loaded = false;

  /// The language code currently in use, e.g. `zh_TW` or `en_US`.
  String get currentLanguage => _currentLanguage;

  /// Native display name of the current language, e.g. `繁體中文`.
  String get currentLanguageName =>
      languageNames[_currentLanguage] ?? _currentLanguage;

  /// Whether the asset for the current language has been loaded.
  bool get loaded => _loaded;

  /// Loads the bundled asset for [language] (defaults to [defaultLanguage]).
  Future<void> load([String language = defaultLanguage]) async {
    final path = 'assets/i18n/$language.json';
    final raw = await rootBundle.loadString(path);
    final data = jsonDecode(raw) as Map<String, dynamic>;
    _strings = data.map((key, value) => MapEntry(key, value.toString()));
    _currentLanguage = language;
    _loaded = true;
    notifyListeners();
  }

  /// Switches the language and notifies listeners so the UI rebuilds
  /// immediately. Session memory only; nothing is persisted.
  Future<void> setLanguage(String language) async {
    if (language == _currentLanguage) return;
    try {
      await load(language);
    } catch (_) {
      // Keep the previous language if the asset is missing or invalid.
    }
  }

  /// Returns the translated string for [key], falling back to the key
  /// itself when it is missing. Positional placeholders such as `{0}` are
  /// replaced by [args] in order.
  String t(String key, [List<String> args = const []]) {
    var value = _strings[key] ?? key;
    for (var i = 0; i < args.length; i++) {
      value = value.replaceAll('{$i}', args[i]);
    }
    return value;
  }
}
