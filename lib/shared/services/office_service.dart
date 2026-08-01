import 'package:flutter/foundation.dart';
import '../models/office.dart';

/// Holds the per-Office workspace state (prompt text, output text).
/// Each Office maintains its own independent workspace.
class OfficeWorkspaceState {
  String promptText;
  String outputText;

  OfficeWorkspaceState({
    this.promptText = '',
    this.outputText = '',
  });
}

/// Manages the list of available offices and the currently selected office.
///
/// Offices are managed independently by the Workbench.
/// The Office Switcher reflects workspace contexts.
class OfficeService extends ChangeNotifier {
  final List<Office> _offices = [];
  String _selectedOfficeId = '';
  final Map<String, OfficeWorkspaceState> _workspaceStates = {};

  OfficeService() {
    // Initialize with default offices.
    _initDefaultOffices();
  }

  void _initDefaultOffices() {
    final defaults = [
      createOffice(id: 'ops', name: 'Operations'),
      createOffice(id: 'research', name: 'Research'),
    ];
    _offices.addAll(defaults);
    for (final office in defaults) {
      _workspaceStates[office.id] = OfficeWorkspaceState();
    }
    _selectedOfficeId = _offices.first.id;
  }

  // -- getters --
  List<Office> get offices => List.unmodifiable(_offices);

  Office? get selectedOffice {
    if (_offices.isEmpty) return null;
    return _offices.firstWhere(
      (o) => o.id == _selectedOfficeId,
      orElse: () => _offices.first,
    );
  }

  String get selectedOfficeId => _selectedOfficeId;

  /// The workspace state belonging to the currently selected office.
  OfficeWorkspaceState? get currentWorkspaceState {
    return _workspaceStates[_selectedOfficeId];
  }

  // -- office selection --
  void selectOffice(String officeId) {
    if (_selectedOfficeId == officeId) return;
    _selectedOfficeId = officeId;
    // Ensure workspace state exists.
    if (!_workspaceStates.containsKey(officeId)) {
      _workspaceStates[officeId] = OfficeWorkspaceState();
    }
    notifyListeners();
  }

  // -- workspace state mutations --
  void setPromptText(String text) {
    _workspaceStates[_selectedOfficeId]?.promptText = text;
    notifyListeners();
  }

  void setOutputText(String text) {
    _workspaceStates[_selectedOfficeId]?.outputText = text;
    notifyListeners();
  }
}