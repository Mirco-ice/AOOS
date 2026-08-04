import 'dart:io';

import 'package:flutter/material.dart';
import '../localization/localization_service.dart';
import 'markdown_view.dart';

/// The kind of content held by a Workbench tab.
enum WorkspaceTabKind { board, conversation, document }

/// A browser-style tab in the Workbench center panel.
///
/// PR39: the center panel becomes a tabbed browser of Conversations.
///   - [WorkspaceTabKind.board]: the Board Workspace.
///   - [WorkspaceTabKind.conversation]: a Conversation for a Department.
///   - [WorkspaceTabKind.document]: a read-only Markdown document opened from
///     the Runtime Explorer (double-click).
class WorkspaceTabInfo {
  final String id;
  final String title;
  final WorkspaceTabKind kind;
  final String? department;
  final File? file;

  const WorkspaceTabInfo({
    required this.id,
    required this.title,
    required this.kind,
    this.department,
    this.file,
  });

  /// Whether this tab can be closed by the user. The Board tab is pinned and
  /// always present.
  bool get isClosable => kind != WorkspaceTabKind.board;
}

/// Horizontal browser-style tab bar: `Board │ PR38 │ Architecture │ +`.
class WorkspaceTabBar extends StatelessWidget {
  final List<WorkspaceTabInfo> tabs;
  final int activeIndex;
  final ValueChanged<int> onSelect;
  final ValueChanged<int> onClose;
  final VoidCallback onAdd;

  /// Called when a tab is dragged to a new position. Defaults to no-op so
  /// existing callers keep compiling without reorder support.
  final void Function(int from, int to)? onReorder;

  const WorkspaceTabBar({
    super.key,
    required this.tabs,
    required this.activeIndex,
    required this.onSelect,
    required this.onClose,
    required this.onAdd,
    this.onReorder,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = LocalizationService.instance.t;

    return Container(
      height: 40,
      color: theme.colorScheme.surfaceContainerLow,
      child: Row(
        children: [
          Expanded(
            child: ReorderableListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              buildDefaultDragHandles: false,
              onReorderItem: onReorder == null
                  ? null
                  : (oldIndex, newIndex) {
                      onReorder!(oldIndex, newIndex);
                    },
              children: [
                for (var i = 0; i < tabs.length; i++)
                  ReorderableDragStartListener(
                    key: ValueKey('tab:$i:${tabs[i].id}'),
                    index: i,
                    enabled: onReorder != null,
                    child: _buildTab(theme, i),
                  ),
              ],
            ),
          ),
          IconButton(
            onPressed: onAdd,
            tooltip: t('new_conversation'),
            icon: const Icon(Icons.add),
            iconSize: 18,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  Widget _buildTab(ThemeData theme, int index) {
    final tab = tabs[index];
    final selected = index == activeIndex;
    final t = LocalizationService.instance.t;
    final title = tab.kind == WorkspaceTabKind.board
        ? t('board')
        : tab.title;

    return InkWell(
      onTap: () => onSelect(index),
      child: Container(
        margin: const EdgeInsets.only(right: 4.0, top: 6.0, bottom: 6.0),
        padding: const EdgeInsets.symmetric(horizontal: 10.0),
        decoration: BoxDecoration(
          color: selected
              ? theme.colorScheme.surface
              : Colors.transparent,
          border: Border(
            top: BorderSide(
              color: selected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              tab.kind == WorkspaceTabKind.board
                  ? Icons.account_balance_outlined
                  : tab.kind == WorkspaceTabKind.conversation
                      ? Icons.chat_bubble_outline
                      : Icons.description_outlined,
              size: 14,
              color: selected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Text(
              title,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            if (tab.isClosable) ...[
              const SizedBox(width: 4),
              InkWell(
                onTap: () => onClose(index),
                child: Padding(
                  padding: const EdgeInsets.all(2.0),
                  child: Icon(
                    Icons.close,
                    size: 12,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A read-only Markdown document tab opened by double-clicking a file in the
/// Runtime Explorer. Shows the file name and its content as plain selectable
/// text. No editing, no HTML rendering.
class DocumentTab extends StatefulWidget {
  final File file;

  const DocumentTab({super.key, required this.file});

  @override
  State<DocumentTab> createState() => _DocumentTabState();
}

class _DocumentTabState extends State<DocumentTab> {
  String _content = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final text = await widget.file.readAsString();
      if (!mounted) return;
      setState(() {
        _content = text;
        _loading = false;
      });
    } catch (e) {
      debugPrint('[DocumentTab] Error reading ${widget.file.path}: $e');
      if (!mounted) return;
      setState(() {
        _content = '';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = LocalizationService.instance.t;

    return Container(
      color: theme.colorScheme.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(12.0, 8.0, 12.0, 8.0),
            color: theme.colorScheme.surfaceContainerLow,
            child: Row(
              children: [
                Icon(
                  Icons.description_outlined,
                  size: 16,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    widget.file.path.split(RegExp(r'[/\\]')).last,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Text(
                        t('loading'),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(16.0),
                    child: _content.isEmpty
                        ? Text(
                            t('empty_document'),
                            style: theme.textTheme.bodyMedium,
                          )
                        : MarkdownView(
                            text: _content,
                            style: theme.textTheme.bodyMedium,
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}
