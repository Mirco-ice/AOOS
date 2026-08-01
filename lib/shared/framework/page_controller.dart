import 'package:flutter/material.dart';

/// Lifecycle + command interface for workspace pages.
///
/// Mix this into any [State] subclass to get page lifecycle hooks,
/// command execution, and toolbar customization.
mixin PageControllerMixin {
  /// Called when the page is opened (navigated to).
  void onOpen() {}

  /// Called when the page is refreshed (manually or via command).
  void onRefresh() {}

  /// Called when the page is closed (navigated away).
  void onClose() {}

  /// Execute a command by identifier.
  ///
  /// Return [true] if the command was handled, [false] otherwise.
  bool executeCommand(String commandId, {dynamic argument}) => false;

  /// Provide custom toolbar actions.
  ///
  /// Return an empty list to use only the default toolbar buttons.
  List<Widget> getToolbarActions(BuildContext context) => [];

  /// Whether the page supports search.
  bool get supportSearch => true;

  /// Whether the page supports new.
  bool get supportNew => true;

  /// Whether the page supports delete.
  bool get supportDelete => true;

  /// Whether the page supports edit.
  bool get supportEdit => true;
}