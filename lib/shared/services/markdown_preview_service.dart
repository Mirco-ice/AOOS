import 'dart:io';
import 'package:flutter/foundation.dart';

/// Read-only Markdown preview state for the Runtime Explorer.
///
/// The Workbench previews Markdown documents opened from the Runtime.
/// Holds the currently selected file, its UTF-8 content and a loading flag.
/// No parsing, no indexing and no caching: it only reads the file on demand.
class MarkdownPreviewService extends ChangeNotifier {
  static final MarkdownPreviewService instance = MarkdownPreviewService();

  File? _selectedFile;
  String _content = '';
  bool _isLoading = false;

  /// The file currently being previewed, if any.
  File? get selectedFile => _selectedFile;

  /// The UTF-8 content of [selectedFile].
  String get content => _content;

  /// True while [open] is reading the file.
  bool get isLoading => _isLoading;

  /// Opens [file] and reads its UTF-8 content for preview.
  ///
  /// The loading flag is set immediately so the UI can react; the content is
  /// read once and replaced on the next [open].
  Future<void> open(File file) async {
    if (_selectedFile?.path == file.path && !_isLoading) return;
    _selectedFile = file;
    _content = '';
    _isLoading = true;
    notifyListeners();
    try {
      final text = await file.readAsString();
      _content = text;
    } catch (e) {
      debugPrint('[MarkdownPreviewService] Error reading ${file.path}: $e');
      _content = '';
    }
    _isLoading = false;
    notifyListeners();
  }

  /// Clears the current preview.
  void clear() {
    if (_selectedFile == null && _content.isEmpty && !_isLoading) return;
    _selectedFile = null;
    _content = '';
    _isLoading = false;
    notifyListeners();
  }
}
