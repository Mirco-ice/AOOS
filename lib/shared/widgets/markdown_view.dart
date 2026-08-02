import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Renders a Markdown document as styled, selectable text.
///
/// Lightweight renderer covering the SPEC-001 §11 AI Output set: headings,
/// bold / italic / inline code, fenced code blocks, unordered lists,
/// checklists and simple tables. Images are reserved for the future and
/// render as their alt text.
///
/// The output is plain `Text.rich`, so no network, no HTML and no WebView is
/// involved. Rendering is per-line and cheap enough to run on every streamed
/// token.
class MarkdownView extends StatefulWidget {
  final String text;

  /// Base text style for body content.
  final TextStyle? style;

  const MarkdownView({super.key, required this.text, this.style});

  @override
  State<MarkdownView> createState() => _MarkdownViewState();
}

class _MarkdownViewState extends State<MarkdownView> {
  List<InlineSpan>? _spans;
  ThemeData? _theme;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final theme = Theme.of(context);
    if (_theme != theme) {
      _theme = theme;
      _spans = _parse(widget.text, _bodyStyle(theme), theme);
    }
  }

  @override
  void didUpdateWidget(MarkdownView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.style != widget.style) {
      _spans = _parse(widget.text, _bodyStyle(Theme.of(context)), _theme!);
    }
  }

  TextStyle _bodyStyle(ThemeData theme) =>
      widget.style ?? theme.textTheme.bodySmall!;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SelectableText.rich(
      TextSpan(style: _bodyStyle(theme), children: _spans),
    );
  }

  /// Parses [markdown] into a list of inline spans.
  static List<InlineSpan> _parse(
    String markdown,
    TextStyle body,
    ThemeData theme,
  ) {
    final codeStyle = body.copyWith(
      fontFamily: 'monospace',
      backgroundColor: theme.colorScheme.surfaceContainerHighest,
    );

    final spans = <InlineSpan>[];
    final lines = markdown.split('\n');
    var inCodeBlock = false;
    final tableRows = <List<String>>[];

    void flushTable() {
      if (tableRows.isNotEmpty) {
        _addTable(spans, tableRows, body, theme);
        tableRows.clear();
      }
    }

    for (final rawLine in lines) {
      final line = rawLine;
      final trimmed = line.trimRight();

      // Fenced code block.
      if (trimmed.startsWith('```')) {
        if (inCodeBlock) {
          inCodeBlock = false;
          spans.add(const TextSpan(text: '\n'));
        } else {
          inCodeBlock = true;
          spans.add(const TextSpan(text: '\n'));
        }
        continue;
      }
      if (inCodeBlock) {
        spans.add(TextSpan(text: line, style: codeStyle));
        spans.add(const TextSpan(text: '\n'));
        continue;
      }

      // Table: a separator row of only `---` cells keeps the header; the
      // table is flushed when a non-table line arrives.
      if (trimmed.startsWith('|') && _isTableSeparator(trimmed)) {
        continue;
      }
      if (trimmed.startsWith('|')) {
        tableRows.add(_splitRow(trimmed));
        continue;
      }
      flushTable();

      // Horizontal rule.
      if (RegExp(r'^\s*(-{3,}|\*{3,}|_{3,})\s*$').hasMatch(trimmed)) {
        spans.add(const TextSpan(text: '\n'));
        continue;
      }

      // Checkbox list item.
      final checkbox = RegExp(r'^\s*[-*]\s*\[([ xX])\]\s+(.*)$')
          .firstMatch(trimmed);
      if (checkbox != null) {
        final checked = checkbox.group(1) == 'x' || checkbox.group(1) == 'X';
        spans.add(TextSpan(
          text: '${checked ? '☑' : '☐'} ',
          style: body,
        ));
        spans.addAll(_inline(checkbox.group(2)!, body, theme));
        spans.add(const TextSpan(text: '\n'));
        continue;
      }

      // Unordered list item.
      final list = RegExp(r'^\s*[-*+]\s+(.*)$').firstMatch(trimmed);
      if (list != null) {
        spans.add(TextSpan(text: '• '));
        spans.addAll(_inline(list.group(1)!, body, theme));
        spans.add(const TextSpan(text: '\n'));
        continue;
      }

      // Heading.
      final heading = RegExp(r'^(#{1,4})\s+(.*)$').firstMatch(trimmed);
      if (heading != null) {
        final level = heading.group(1)!.length;
        final fontSize = math.max(11.0, (body.fontSize ?? 12.0) + (4 - level) * 2);
        final style = body.copyWith(
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
        );
        spans.add(TextSpan(style: style, children: _inline(heading.group(2)!, body, theme)));
        spans.add(const TextSpan(text: '\n'));
        continue;
      }

      // Block quote.
      final quote = RegExp(r'^>\s?(.*)$').firstMatch(trimmed);
      if (quote != null) {
        spans.add(TextSpan(
          style: body.copyWith(color: theme.colorScheme.onSurfaceVariant),
          children: _inline(quote.group(1)!, body, theme),
        ));
        spans.add(const TextSpan(text: '\n'));
        continue;
      }

      // Plain paragraph.
      if (trimmed.isNotEmpty) {
        spans.addAll(_inline(trimmed, body, theme));
        spans.add(const TextSpan(text: '\n'));
      } else {
        spans.add(const TextSpan(text: '\n'));
      }
    }

    if (inCodeBlock) {
      spans.add(const TextSpan(text: '\n'));
    }
    flushTable();
    return spans;
  }

  static bool _isTableSeparator(String line) {
    final cells = line.trim().split('|').where((c) => c.trim().isNotEmpty);
    if (cells.isEmpty) return false;
    return cells.every((c) => RegExp(r'^:?-{3,}:?$').hasMatch(c.trim()));
  }

  static List<String> _splitRow(String line) {
    return line
        .split('|')
        .where((c) => c.trim().isNotEmpty)
        .map((c) => c.trim())
        .toList();
  }

  /// Adds a rendered table (one TextSpan per line, columns separated by two
  /// spaces) to [spans].
  static void _addTable(
    List<InlineSpan> spans,
    List<List<String>> rows,
    TextStyle body,
    ThemeData theme,
  ) {
    if (rows.isEmpty) return;
    final width = rows.first.length;
    for (var r = 0; r < rows.length; r++) {
      final row = rows[r];
      final cells = [
        for (var c = 0; c < width; c++) row.length > c ? row[c] : '',
      ];
      spans.add(TextSpan(
        text: cells.join('  '),
        style: r == 0
            ? body.copyWith(fontWeight: FontWeight.bold)
            : body.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ));
      spans.add(const TextSpan(text: '\n'));
    }
    spans.add(const TextSpan(text: '\n'));
  }

  /// Parses [text] for inline formatting (bold, italic, inline code, images)
  /// and returns the resulting spans. Plain text between matches becomes
  /// unstyled spans.
  static List<InlineSpan> _inline(
    String text,
    TextStyle body,
    ThemeData theme,
  ) {
    final spans = <InlineSpan>[];
    final bold = RegExp(r'\*\*(.+?)\*\*');
    final code = RegExp(r'`([^`]+)`');
    final image = RegExp(r'!\[([^\]]*)\]\([^)]*\)');
    final italic = RegExp(r'(?<![*`])\*([^*]+)\*(?![*`])');
    // Groups: 1 = bold content, 2 = code content, 3 = image alt,
    //         4 = italic content, 5 = whole alternative.
    final combined = RegExp(
      '(?:${bold.pattern})|(?:${code.pattern})|(?:${image.pattern})|'
      '(?:${italic.pattern})',
    );

    var cursor = 0;
    for (final m in combined.allMatches(text)) {
      if (m.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, m.start)));
      }
      final matched = m.group(0)!;
      if (matched.startsWith('**')) {
        spans.addAll(_inline(m.group(1)!, body, theme));
      } else if (matched.startsWith('`')) {
        spans.add(TextSpan(
          text: m.group(2)!,
          style: body.copyWith(
            fontFamily: 'monospace',
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
          ),
        ));
      } else if (matched.startsWith('![')) {
        spans.add(TextSpan(
          text: m.group(3)!.isEmpty ? '(image)' : m.group(3),
          style: body.copyWith(
            fontStyle: FontStyle.italic,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ));
      } else if (matched.startsWith('*') && matched.endsWith('*')) {
        spans.add(TextSpan(
          style: body.copyWith(fontStyle: FontStyle.italic),
          children: _inline(m.group(4)!, body, theme),
        ));
      } else {
        spans.add(TextSpan(text: matched));
      }
      cursor = m.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }
    return spans;
  }
}
