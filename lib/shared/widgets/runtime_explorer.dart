import 'dart:io';

import 'package:flutter/material.dart';
import '../localization/localization_service.dart';
import '../services/markdown_preview_service.dart';
import '../services/runtime_folder_service.dart';
import '../services/runtime_guard_service.dart';
import '../services/runtime_metadata_service.dart';
import '../services/runtime_relation_service.dart';

/// RIGHT panel: Runtime Explorer
/// Browses a real local Runtime folder directly from the filesystem.
/// Read-only: folders and Markdown files only. No editing, copying or
/// importing.
///
/// The Explorer always reflects the Runtime automatically: when a report is
/// saved back to Runtime it refreshes, expands the Reports folder, selects the
/// new file and previews it. No manual Refresh is ever needed.
class RuntimeExplorer extends StatefulWidget {
  const RuntimeExplorer({super.key});

  @override
  State<RuntimeExplorer> createState() => _RuntimeExplorerState();
}

class _RuntimeExplorerState extends State<RuntimeExplorer> {
  /// Directory paths currently expanded in the tree.
  final Set<String> _expandedPaths = <String>{};

  /// The Runtime Root the expanded set belongs to.
  String? _expandedRoot;

  @override
  void initState() {
    super.initState();
    RuntimeFolderService.instance.addListener(_onRuntimeChanged);
    MarkdownPreviewService.instance.addListener(_onPreviewChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncGuard();
    });
  }

  @override
  void dispose() {
    RuntimeFolderService.instance.removeListener(_onRuntimeChanged);
    MarkdownPreviewService.instance.removeListener(_onPreviewChanged);
    super.dispose();
  }

  /// Reacts to Runtime changes: a new folder was picked or a document was
  /// selected (including a freshly saved report). The tree rebuilds (refresh)
  /// and reveals the folders leading to the selected document.
  void _onRuntimeChanged() {
    if (!mounted) return;
    final service = RuntimeFolderService.instance;
    setState(() {
      final root = service.rootPath;
      if (root == null || root.isEmpty) {
        _expandedPaths.clear();
        _expandedRoot = null;
        return;
      }
      if (_expandedRoot != root) {
        // New Runtime Root: start with the root folder expanded.
        _expandedRoot = root;
        _expandedPaths
          ..clear()
          ..add(root);
      }
      final selected = service.selectedFile;
      if (selected != null) {
        _expandedPaths.addAll(_directoryAncestors(selected.path));
      }
    });
    _syncGuard();
  }

  /// Runs the Runtime Guard against the current root, or clears it when no
  /// Runtime is open. The warning appears only after a Runtime is scanned.
  void _syncGuard() {
    final root = RuntimeFolderService.instance.rootPath;
    if (root == null || root.isEmpty) {
      RuntimeGuardService.instance.reset();
    } else {
      RuntimeGuardService.instance.scan(root);
    }
  }

  /// Reveals the folders leading to the currently previewed document
  /// (e.g. auto-expands `Reports` after a report is saved).
  void _onPreviewChanged() {
    if (!mounted) return;
    final file = MarkdownPreviewService.instance.selectedFile;
    if (file == null) return;
    setState(() {
      final root = RuntimeFolderService.instance.rootPath;
      if (root != null) _expandedPaths.add(root);
      _expandedPaths.addAll(_directoryAncestors(file.path));
    });
  }

  void _togglePath(String path) {
    setState(() {
      if (!_expandedPaths.add(path)) {
        _expandedPaths.remove(path);
      }
    });
  }

  /// Every directory between [filePath]'s parent and the filesystem root.
  List<String> _directoryAncestors(String filePath) {
    final result = <String>[];
    var dir = File(filePath).parent;
    while (true) {
      result.add(dir.path);
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final service = RuntimeFolderService.instance;
    final t = LocalizationService.instance.t;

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
                  Icons.folder_outlined,
                  size: 16,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    t('runtime_explorer'),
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
          // Unknown-folder warning from the Runtime Guard (filesystem concern
          // shown in the Explorer, never in Governance).
          ListenableBuilder(
            listenable: RuntimeGuardService.instance,
            builder: (context, _) {
              final guard = RuntimeGuardService.instance;
              if (!guard.scanned || !guard.hasUnknownFolders) {
                return const SizedBox.shrink();
              }
              return _UnknownRuntimeFolderWarning(
                unknownFolders: guard.unknownFolders,
              );
            },
          ),
          // Body
          Expanded(
            child: service.hasFolder
                ? _buildTree(theme, service)
                : _buildEmptyState(theme, service),
          ),
          // Read-only metadata readout for the selected object.
          const _ObjectMetadataReadout(),
        ],
      ),
    );
  }

  /// Shown when no Runtime folder has been selected yet.
  Widget _buildEmptyState(ThemeData theme, RuntimeFolderService service) {
    final t = LocalizationService.instance.t;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.folder_off_outlined,
              size: 40,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(t('no_runtime_selected'), style: theme.textTheme.bodyMedium),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: service.openFolderPicker,
              icon: const Icon(Icons.folder_open),
              label: Text(t('open_runtime_folder')),
            ),
          ],
        ),
      ),
    );
  }

  /// Tree view of the selected Runtime root folder.
  Widget _buildTree(ThemeData theme, RuntimeFolderService service) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12.0, 4.0, 12.0, 8.0),
            child: Text(
              service.rootPath ?? '',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          RuntimeTreeNode(
            service: service,
            entry: RuntimeFolderEntry(
              name: service.rootName,
              path: service.rootPath!,
              isDirectory: true,
              isMarkdown: false,
            ),
            isRoot: true,
            expandedPaths: _expandedPaths,
            onToggle: _togglePath,
          ),
        ],
      ),
    );
  }
}

/// A single node in the Runtime folder tree.
///
/// Public so other panels (e.g. Governance) can reuse the same browse-only
/// tree for folders from the real Runtime.
///
/// When [expandedPaths] and [onToggle] are provided the expand/collapse state
/// is controlled by the parent (used by the Runtime Explorer to auto-expand);
/// otherwise the node manages its own state.
class RuntimeTreeNode extends StatefulWidget {
  final RuntimeFolderService service;
  final RuntimeFolderEntry entry;
  final bool isRoot;

  /// Directory paths expanded by the parent, when in controlled mode.
  final Set<String>? expandedPaths;

  /// Called with the toggled directory path, when in controlled mode.
  final ValueChanged<String>? onToggle;

  const RuntimeTreeNode({
    super.key,
    required this.service,
    required this.entry,
    this.isRoot = false,
    this.expandedPaths,
    this.onToggle,
  });

  @override
  State<RuntimeTreeNode> createState() => _RuntimeTreeNodeState();
}

class _RuntimeTreeNodeState extends State<RuntimeTreeNode> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.isRoot;
  }

  bool get _isExpanded =>
      widget.expandedPaths?.contains(widget.entry.path) ?? _expanded;

  void _toggle() {
    if (widget.expandedPaths != null) {
      widget.onToggle?.call(widget.entry.path);
      return;
    }
    setState(() {
      _expanded = !_expanded;
    });
  }

  IconData _getIcon(RuntimeFolderEntry entry) {
    if (entry.isDirectory) {
      return _isExpanded ? Icons.folder_open : Icons.folder;
    }
    return Icons.description_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final children = widget.entry.isDirectory
        ? widget.service.listChildren(widget.entry.path)
        : const <RuntimeFolderEntry>[];
    final hasChildren = children.isNotEmpty;

    // The file currently highlighted in the explorer; opening a Markdown
    // document also previews it in the Workbench.
    final isSelected = widget.entry.isMarkdown &&
        widget.service.selectedFile?.path == widget.entry.path;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          onTap: widget.entry.isDirectory
              ? _toggle
              : widget.entry.isMarkdown
                  ? () {
                      widget.service
                          .selectFile(File(widget.entry.path));
                      MarkdownPreviewService.instance
                          .open(File(widget.entry.path));
                    }
                  : null,
          selected: isSelected,
          selectedTileColor: theme.colorScheme.primaryContainer
              .withValues(alpha: 0.4),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 8.0, vertical: 0),
          leading: widget.entry.isDirectory
              ? SizedBox(
                  width: 20,
                  child: Icon(
                    _isExpanded ? Icons.arrow_drop_down : Icons.arrow_right,
                    size: 16,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                )
              : const SizedBox(width: 20),
          title: Row(
            children: [
              Icon(
                _getIcon(widget.entry),
                size: 18,
                color: widget.entry.isDirectory
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  widget.entry.name,
                  style: theme.textTheme.bodySmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        if (_isExpanded && hasChildren)
          Padding(
            padding: const EdgeInsets.only(left: 12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final child in children)
                  RuntimeTreeNode(
                    service: widget.service,
                    entry: child,
                    expandedPaths: widget.expandedPaths,
                    onToggle: widget.onToggle,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Informational warning listing unknown top-level Runtime folders.
///
/// The Guard never modifies these folders; it only reports them.
class _UnknownRuntimeFolderWarning extends StatelessWidget {
  final List<String> unknownFolders;

  const _UnknownRuntimeFolderWarning({required this.unknownFolders});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = LocalizationService.instance.t;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(8.0, 8.0, 8.0, 0),
      padding: const EdgeInsets.all(10.0),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(6.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            t('runtime_guard_unknown_title'),
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onErrorContainer,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          for (final folder in unknownFolders)
            Padding(
              padding: const EdgeInsets.only(left: 4.0),
              child: Text(
                folder,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onErrorContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const SizedBox(height: 6),
          _WarningLine(text: t('runtime_guard_unknown_desc')),
          _WarningLine(text: t('runtime_guard_untouched')),
          _WarningLine(text: t('runtime_guard_action_required')),
          _WarningLine(text: t('runtime_guard_informational')),
        ],
      ),
    );
  }
}

/// A single informational line inside the warning banner.
class _WarningLine extends StatelessWidget {
  final String text;

  const _WarningLine({required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.0),
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onErrorContainer,
        ),
      ),
    );
  }
}

/// Read-only metadata readout for the object currently highlighted in the
/// Runtime Explorer.
///
/// Shows the Object Type, ID and Related entries of the selected Markdown
/// document when it carries a valid Runtime metadata block. Purely
/// informational: nothing here reads as context and nothing is ever modified.
class _ObjectMetadataReadout extends StatelessWidget {
  const _ObjectMetadataReadout();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = LocalizationService.instance.t;

    return ListenableBuilder(
      listenable: Listenable.merge([
        RuntimeFolderService.instance,
        MarkdownPreviewService.instance,
      ]),
      builder: (context, _) {
        final file = RuntimeFolderService.instance.selectedFile;
        if (file == null || !file.path.toLowerCase().endsWith('.md')) {
          return const SizedBox.shrink();
        }
        final content = MarkdownPreviewService.instance.content;
        if (content.isEmpty) return const SizedBox.shrink();

        final doc = RuntimeMetadataService.instance.parse(content);
        final objectType = (doc.metadata['ObjectType'] ?? '').trim();
        final id = (doc.metadata['ID'] ?? '').trim();
        // Only files with a valid metadata block are objects.
        if (objectType.isEmpty || id.isEmpty) {
          return const SizedBox.shrink();
        }

        final related = RuntimeMetadataService.splitList(
          doc.metadata['Related'],
        );
        final relations = RuntimeRelationService.instance;

        return Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(8.0, 4.0, 8.0, 8.0),
          padding: const EdgeInsets.all(10.0),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(6.0),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                t('object_metadata'),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              _MetadataLine(label: t('object_type'), value: objectType),
              _MetadataLine(label: t('object_id'), value: id),
              if (related.isNotEmpty)
                _MetadataLine(
                  label: t('object_related'),
                  value: related.join(', '),
                ),
              if (relations.relatedTo(id).isNotEmpty)
                _MetadataLine(
                  label: t('object_relations'),
                  value: relations.relatedTo(id).join(', '),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// A single label/value row inside the object metadata readout.
class _MetadataLine extends StatelessWidget {
  final String label;
  final String value;

  const _MetadataLine({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodySmall,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
