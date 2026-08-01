import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'command_manager.dart';

/// Maps a [LogicalKeyboardKey] to a command identifier.
class KeyboardShortcutEntry {
  final LogicalKeyboardKey key;
  final String commandId;
  final bool requireCtrl;

  const KeyboardShortcutEntry({
    required this.key,
    required this.commandId,
    this.requireCtrl = true,
  });
}

/// Built-in keyboard shortcuts for the workspace.
class WorkspaceKeyboardShortcuts {
  static const List<KeyboardShortcutEntry> entries = [
    KeyboardShortcutEntry(
      key: LogicalKeyboardKey.keyF,
      commandId: 'search',
    ),
    KeyboardShortcutEntry(
      key: LogicalKeyboardKey.keyR,
      commandId: 'refresh',
    ),
    KeyboardShortcutEntry(
      key: LogicalKeyboardKey.keyN,
      commandId: 'new',
    ),
    KeyboardShortcutEntry(
      key: LogicalKeyboardKey.delete,
      commandId: 'delete',
      requireCtrl: false,
    ),
    KeyboardShortcutEntry(
      key: LogicalKeyboardKey.escape,
      commandId: 'escape',
      requireCtrl: false,
    ),
  ];
}

/// Custom Intent that carries the pressed keys.
class ActivateIntent extends Intent {
  final Set<LogicalKeyboardKey> keys;
  const ActivateIntent({required this.keys});
}

/// Widget that listens for keyboard shortcuts and dispatches commands.
class WorkspaceKeyboardHandler extends StatelessWidget {
  final CommandManager commandManager;
  final List<KeyboardShortcutEntry> shortcuts;
  final Widget child;

  const WorkspaceKeyboardHandler({
    super.key,
    required this.commandManager,
    required this.child,
    this.shortcuts = WorkspaceKeyboardShortcuts.entries,
  });

  void _handlePressed(ActivateIntent intent) {
    final keys = intent.keys;
    for (final entry in shortcuts) {
      final hasCtrl = keys.contains(LogicalKeyboardKey.controlLeft) ||
          keys.contains(LogicalKeyboardKey.controlRight);

      if (entry.requireCtrl && !hasCtrl) continue;
      if (!entry.requireCtrl && hasCtrl) continue;

      if (keys.contains(entry.key)) {
        commandManager.execute(entry.commandId);
        break;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: _buildShortcuts(),
      child: Actions(
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: _handlePressed,
          ),
        },
        child: child,
      ),
    );
  }

  Map<LogicalKeySet, Intent> _buildShortcuts() {
    final Map<LogicalKeySet, Intent> map = {};
    for (final entry in shortcuts) {
      final LogicalKeySet keySet;
      if (entry.requireCtrl) {
        keySet = LogicalKeySet(
          LogicalKeyboardKey.controlLeft,
          entry.key,
        );
      } else {
        keySet = LogicalKeySet(entry.key);
      }
      map[keySet] = ActivateIntent(keys: keySet.keys.toSet());
    }
    return map;
  }
}