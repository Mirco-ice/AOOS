import 'dart:io';

import 'package:flutter/material.dart';
import '../localization/localization_service.dart';
import '../services/runtime_folder_service.dart';

/// LEFT panel: Conversation List.
///
/// PR39 conversation-first Workbench: the left sidebar lists conversations
/// grouped by Department, straight from the existing Runtime data. No new
/// Conversation model is introduced: a conversation is an existing Markdown
/// document under a Department's `Reports` folder (or the Board's folder).
///
/// Tapping a conversation asks the Workbench to open (or switch to) a
/// Conversation tab for that Department.
class ConversationListPanel extends StatelessWidget {
  final VoidCallback onOpenBoard;
  final void Function(String department) onOpenConversation;
  final void Function(File file) onOpenDocument;

  /// Collapses the sidebar into a narrow rail. Optional: when null the panel
  /// has no collapse button.
  final VoidCallback? onCollapse;

  const ConversationListPanel({
    super.key,
    required this.onOpenBoard,
    required this.onOpenConversation,
    required this.onOpenDocument,
    this.onCollapse,
  });

  /// A light group glyph per department. Falls back to a generic folder icon.
  static String _departmentGlyph(String name) {
    return switch (name.toLowerCase()) {
      'board' => '🏛',
      'product' => '📦',
      'architecture' => '🏗',
      'market' => '📈',
      'design' => '🎨',
      _ => '📁',
    };
  }

  /// The report id without the `.md` extension.
  static String _stripExtension(String name) {
    return name.toLowerCase().endsWith('.md')
        ? name.substring(0, name.length - 3)
        : name;
  }

  /// Reports under `<root>/04_Workspace/Departments/<dept>/Reports/`.
  List<RuntimeFolderEntry> _reportsFor(
    RuntimeFolderService service,
    String dept,
  ) {
    final root = service.rootPath;
    if (root == null || root.isEmpty) return const [];
    return service
        .listChildren(
          '$root/${RuntimeFolderService.departmentsFolder}/$dept/Reports',
        )
        .where((e) => e.isMarkdown)
        .toList();
  }

  /// The most recent Markdown reports across every Department, newest first.
  ///
  /// "Recent" is derived from the on-disk modified time of each report, so the
  /// list always reflects the Runtime. Used by the Recent section of the
  /// sidebar. Empty when no Runtime is open.
  List<(String department, RuntimeFolderEntry entry)> _recentReports(
    RuntimeFolderService service,
  ) {
    final root = service.rootPath;
    if (root == null || root.isEmpty) return const [];
    final items = <(String, RuntimeFolderEntry)>[];
    for (final dept in service.departments) {
      for (final report in _reportsFor(service, dept)) {
        items.add((dept, report));
      }
    }
    items.sort((a, b) {
      final ta = File(a.$2.path).lastModifiedSync();
      final tb = File(b.$2.path).lastModifiedSync();
      return tb.compareTo(ta);
    });
    return items.take(5).toList();
  }

  /// Markdown documents under `<root>/01_Governance/02_Board/`.
  List<RuntimeFolderEntry> _boardDocuments(RuntimeFolderService service) {
    final root = service.rootPath;
    if (root == null || root.isEmpty) return const [];
    return service
        .listChildren(
          '$root/${RuntimeFolderService.governanceFolder}/'
          '${RuntimeFolderService.boardFolder}',
        )
        .where((e) => e.isMarkdown)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = LocalizationService.instance.t;

    return ListenableBuilder(
      listenable: RuntimeFolderService.instance,
      builder: (context, _) {
        final service = RuntimeFolderService.instance;
        final departments = service.departments;
        final boardDocs = _boardDocuments(service);
        final recent = _recentReports(service);

        return Container(
          color: theme.colorScheme.surfaceDim,
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: Row(
                  children: [
                    Icon(
                      Icons.forum_outlined,
                      size: 16,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        t('conversations'),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (onCollapse != null)
                      IconButton(
                        onPressed: onCollapse,
                        tooltip: t('collapse_sidebar'),
                        icon: const Icon(Icons.chevron_left, size: 18),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // Groups
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (recent.isNotEmpty) ...[
                        _GroupHeader(
                          glyph: '🕘',
                          title: t('recent'),
                        ),
                        for (final item in recent)
                          _ConversationTile(
                            title:
                                '${_stripExtension(item.$2.name)} · ${item.$1}',
                            onTap: () {
                              // D3: keep the sidebar's "current" department in
                              // sync so a new conversation (+ tab) follows it.
                              RuntimeFolderService.instance
                                  .selectDepartment(item.$1);
                              onOpenConversation(item.$1);
                            },
                          ),
                        const Divider(height: 1),
                      ],
                      _GroupHeader(
                        glyph: _departmentGlyph('board'),
                        title: t('board'),
                      ),
                      Material(
                        type: MaterialType.transparency,
                        child: ListTile(
                          dense: true,
                          onTap: onOpenBoard,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 8.0,
                            vertical: 0,
                          ),
                          leading: Icon(
                            Icons.account_balance_outlined,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                          title: Text(
                            t('board_workspace'),
                            style: theme.textTheme.bodySmall,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      for (final doc in boardDocs)
                        _ConversationTile(
                          title: _stripExtension(doc.name),
                          onTap: () => onOpenDocument(File(doc.path)),
                        ),
                      const Divider(height: 1),
                      if (departments.isEmpty)
                        _EmptyRow(t('no_conversations'))
                      else
                        for (final name in departments) ...[
                          _GroupHeader(
                            glyph: _departmentGlyph(name),
                            title: name,
                            onTap: () {
                              RuntimeFolderService.instance
                                  .selectDepartment(name);
                              onOpenConversation(name);
                            },
                          ),
                          if (name == RuntimeFolderService.instance
                                  .selectedDepartment &&
                              _reportsFor(service, name).isEmpty)
                            _EmptyRow(t('no_conversations')),
                          for (final report in _reportsFor(service, name))
                            _ConversationTile(
                              title: _stripExtension(report.name),
                              onTap: () {
                                RuntimeFolderService.instance
                                    .selectDepartment(name);
                                onOpenConversation(name);
                              },
                            ),
                        ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A department group header. When [onTap] is set the whole header is a
/// tappable row that opens the Department Workspace (PR41).
class _GroupHeader extends StatelessWidget {
  final String glyph;
  final String title;
  final VoidCallback? onTap;

  const _GroupHeader({
    required this.glyph,
    required this.title,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
      child: Text(
        '$glyph  $title',
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
    if (onTap == null) return content;
    return InkWell(onTap: onTap, child: content);
  }
}

/// A single conversation row.
class _ConversationTile extends StatelessWidget {
  final String title;
  final VoidCallback onTap;

  const _ConversationTile({required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        dense: true,
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 0),
        leading: const SizedBox(width: 16),
        title: Row(
          children: [
            Icon(
              Icons.chat_bubble_outline,
              size: 16,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                title,
                style: theme.textTheme.bodySmall,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Empty placeholder row.
class _EmptyRow extends StatelessWidget {
  final String text;

  const _EmptyRow(this.text);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
