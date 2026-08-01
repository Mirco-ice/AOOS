import 'package:flutter/material.dart';

/// Holds shared workspace state for the currently active page.
///
/// Provides:
/// - current page identifier
/// - search text
class WorkspaceContext extends ChangeNotifier {
  String _currentPage = 'dashboard';
  String _searchText = '';

  // -- getters --
  String get currentPage => _currentPage;
  String get searchText => _searchText;

  // -- setters --
  void setCurrentPage(String page) {
    _currentPage = page;
    notifyListeners();
  }

  void setSearchText(String text) {
    _searchText = text;
    notifyListeners();
  }

  /// Reset to defaults.
  void clearFilters() {
    _searchText = '';
    notifyListeners();
  }
}