import 'package:flutter/material.dart';

/// Standard command identifiers used across the workspace.
class CommandIds {
  CommandIds._();

  static const String refresh = 'refresh';
  static const String search = 'search';
  static const String newObject = 'new';
  static const String delete = 'delete';
  static const String edit = 'edit';
  static const String escape = 'escape';
}

/// A command that can be executed by the workspace.
class WorkspaceCommand {
  final String id;
  final String label;
  final IconData icon;
  final bool isEnabled;
  final bool isVisible;
  final VoidCallback onExecute;

  const WorkspaceCommand({
    required this.id,
    required this.label,
    required this.icon,
    this.isEnabled = true,
    this.isVisible = true,
    required this.onExecute,
  });
}

/// Manages a set of workspace commands and dispatches execution.
class CommandManager extends ChangeNotifier {
  final Map<String, WorkspaceCommand> _commands = {};

  /// Register or update a command.
  void register(WorkspaceCommand command) {
    _commands[command.id] = command;
    notifyListeners();
  }

  /// Remove a command.
  void unregister(String id) {
    _commands.remove(id);
    notifyListeners();
  }

  /// Execute a command by id. Returns true if the command was found and enabled.
  bool execute(String id) {
    final command = _commands[id];
    if (command == null || !command.isEnabled) return false;
    command.onExecute();
    return true;
  }

  /// Check if a command is registered and enabled.
  bool isCommandEnabled(String id) =>
      _commands[id]?.isEnabled ?? false;

  /// Get all visible commands.
  List<WorkspaceCommand> get visibleCommands =>
      _commands.values.where((c) => c.isVisible).toList();
}