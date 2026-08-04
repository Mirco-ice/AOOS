import 'package:flutter/foundation.dart';
import 'ollama_adapter.dart';

/// Holds the list of available local AI models and the currently selected
/// one (D2).
///
/// The Workbench reads the selected model at execution time; the top app bar
/// renders the model selector only when a provider is available. When the
/// Ollama server is unreachable there are no models and Execute falls back
/// to the demo Mock Agent.
class ModelService extends ChangeNotifier {
  ModelService._();

  /// Shared application-wide instance.
  static final ModelService instance = ModelService._();

  final OllamaAdapter _adapter = OllamaAdapter();

  List<String> _models = const [];
  String? _selectedModel;
  bool _loading = false;

  /// Local model names, newest from the server.
  List<String> get models => List.unmodifiable(_models);

  /// The model used for the next execution, when one is available.
  String? get selectedModel => _selectedModel;

  /// Whether an AI provider is reachable (a model selector should show).
  bool get hasProvider => _models.isNotEmpty;

  bool get loading => _loading;

  /// Re-queries the local Ollama server.
  ///
  /// Auto-selects the first model so a fresh launch works out of the box
  /// with the real Agent; keeps the current selection when it is still
  /// available.
  Future<void> refresh() async {
    _loading = true;
    notifyListeners();
    final models = await _adapter.fetchModels();
    _models = models;
    if (_selectedModel != null && !models.contains(_selectedModel)) {
      _selectedModel = null;
    }
    if (_selectedModel == null && models.isNotEmpty) {
      _selectedModel = models.first;
    }
    _loading = false;
    notifyListeners();
  }

  /// Selects [model] for future executions.
  void select(String? model) {
    if (_selectedModel == model) return;
    _selectedModel = model;
    notifyListeners();
  }

  /// Test-only: injects a fixed model list and selection so widget tests can
  /// drive the selectors without a live Ollama server.
  @visibleForTesting
  void setModelsForTest(List<String> models, {String? selected}) {
    _models = List.of(models);
    if (selected != null && models.contains(selected)) {
      _selectedModel = selected;
    } else {
      _selectedModel = models.isEmpty ? null : models.first;
    }
    notifyListeners();
  }
}
