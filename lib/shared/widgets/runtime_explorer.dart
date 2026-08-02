import 'dart:io';

import 'package:flutter/material.dart';
import '../localization/localization_service.dart';
import '../services/markdown_preview_service.dart';
import '../services/runtime_folder_service.dart';
import '../services/runtime_guard_service.dart';
import '../services/runtime_loader_service.dart';
import '../services/runtime_metadata_service.dart';
import '../services/runtime_relation_service.dart';

/// RIGHT panel: Runtime Explorer
/// Browses a real local Runtime folder directly from the filesystem.
/// Read-only: folders and Markdown files only. No editing, copying or
/// importing.
///
/// Single-click previews a Markdown file in the Workbench; double-click opens
/// it in a new center tab ([onOpenInTab]).
///
/// The Explorer always reflects the Runtime automatically: when a report is
/// saved back to Runtime it refreshes, expands the Reports folder, selects the
/// new file and previews it. No manual Refresh is ever needed.
///
/// Runtime Objects are never hardcoded here: they are read from the in-memory
/// Runtime Index built by [RuntimeLoaderService] when a Runtime is opened.
class RuntimeExplorer extends StatefulWidget {
  const RuntimeExplorer({super.key, this.onOpenInTab});

  /// Called when a Markdown file is double-clicked; the Workbench opens it in
  /// a new center tab.
  final ValueChanged<File>? onOpenInTab;

  @override
  State<RuntimeExplorer> createState() => _RuntimeExplorerState();
}

/// What the Explorer shows after a Runtime is loaded.
enum _ExplorerView { objects, folders }

class _RuntimeExplorerState extends State<RuntimeExplorer> {
  /// Directory paths currently expanded in the tree.
  final Set<String> _expandedPaths = <String>{};

  /// The Runtime Root the expanded set belongs to.
  String? _expandedRoot;

  /// The currently shown view once a Runtime is loaded.
  _ExplorerView _view = _ExplorerView.objects;

  @override
  void initState() {
    super.initState();
    RuntimeFolderService.instance.addListener(_onRuntimeChanged);
    RuntimeLoaderService.instance.addListener(_onLoaderChanged);
    MarkdownPreviewService.instance.addListener(_onPreviewChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncGuard();
    });
  }

  @override
  void dispose() {
    RuntimeFolderService.instance.removeListener(_onRuntimeChanged);
    RuntimeLoaderService.instance.removeListener(_onLoaderChanged);
    MarkdownPreviewService.instance.removeListener(_onPreviewChanged);
    super.dispose();
  }

  /// Rebuilds when the load status of the RuntimeLoader changes.
  void _onLoaderChanged() {
    if (mounted) setState(() {});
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
            padding: const EdgeInsets.fromLTRB(12.0, 8.0, 4.0, 8.0),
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
                IconButton(
                  onPressed: _openRuntime,
                  tooltip: t('open_runtime'),
                  icon: const Icon(Icons.folder_open),
                  iconSize: 18,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          // Loader status strip: reflects the RuntimeLoader (none/loading/
          // loaded/error). Read-only indicator, never drives the Runtime.
          const _LoaderStatusStrip(),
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
          Expanded(child: _buildBody(theme, service)),
          // Read-only metadata readout for the selected object.
          const _ObjectMetadataReadout(),
        ],
      ),
    );
  }

  /// Opens the native folder picker through the RuntimeLoader and, when the
  /// chosen folder fails validation, shows the load-error dialog.
  Future<void> _openRuntime() async {
    final loader = RuntimeLoaderService.instance;
    final ok = await loader.openRuntime();
    if (!ok && mounted && loader.status == RuntimeLoadStatus.error) {
      await _showLoadErrorDialog(loader.error);
    }
  }

  /// Validation-error dialog shown when the chosen folder is not a Runtime.
  Future<void> _showLoadErrorDialog(String message) async {
    final t = LocalizationService.instance.t;
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(t('runtime_invalid')),
        content: Text(
          message.isEmpty ? t('runtime_invalid_desc') : message,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(t('close')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(t('open_runtime')),
          ),
        ],
      ),
    );
  }

  /// Builds the Explorer body from the RuntimeLoader status. Runtime Objects
  /// come from the loader index (never hardcoded); the folder tree remains a
  /// read-only filesystem browse.
  Widget _buildBody(ThemeData theme, RuntimeFolderService service) {
    final loader = RuntimeLoaderService.instance;
    switch (loader.status) {
      case RuntimeLoadStatus.loading:
        return _buildLoading(theme);
      case RuntimeLoadStatus.error:
        return _buildLoadError(theme, loader);
      case RuntimeLoadStatus.loaded:
        return _buildLoaded(theme, service, loader);
      case RuntimeLoadStatus.none:
        return service.hasFolder
            ? _buildTree(theme, service)
            : _buildEmptyState(theme, service);
    }
  }

  /// Loading indicator shown while a Runtime is being validated/indexed.
  Widget _buildLoading(ThemeData theme) {
    final t = LocalizationService.instance.t;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(height: 12),
          Text(t('runtime_loading'), style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }

  /// Validation failure panel with the reason and an Open Runtime retry.
  Widget _buildLoadError(ThemeData theme, RuntimeLoaderService loader) {
    final t = LocalizationService.instance.t;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 40,
              color: theme.colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(t('runtime_invalid'), style: theme.textTheme.bodyMedium),
            const SizedBox(height: 8),
            Text(
              loader.error.isEmpty ? t('runtime_invalid_desc') : loader.error,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _openRuntime,
              icon: const Icon(Icons.folder_open),
              label: Text(t('open_runtime')),
            ),
          ],
        ),
      ),
    );
  }

  /// Loaded view: Runtime Objects from the loader index plus a switch to the
  /// folder tree.
  Widget _buildLoaded(
    ThemeData theme,
    RuntimeFolderService service,
    RuntimeLoaderService loader,
  ) {
    final t = LocalizationService.instance.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12.0, 8.0, 12.0, 4.0),
          child: Row(
            children: [
              _ExplorerViewChip(
                label: t('runtime_objects'),
                isSelected: _view == _ExplorerView.objects,
                onTap: () => setState(() => _view = _ExplorerView.objects),
              ),
              const SizedBox(width: 4),
              _ExplorerViewChip(
                label: t('runtime_folders'),
                isSelected: _view == _ExplorerView.folders,
                onTap: () => setState(() => _view = _ExplorerView.folders),
              ),
            ],
          ),
        ),
        Expanded(
          child: _view == _ExplorerView.objects
              ? _buildObjectsList(theme, loader)
              : _buildTree(theme, service),
        ),
      ],
    );
  }

  /// Runtime Objects read from the in-memory Runtime Index, grouped by
  /// Object Type. Tapping an object selects and previews its Markdown file.
  Widget _buildObjectsList(ThemeData theme, RuntimeLoaderService loader) {
    final t = LocalizationService.instance.t;
    if (loader.index.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            t('no_runtime_objects'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final byType = <String, List<RuntimeIndexEntry>>{};
    for (final entry in loader.index) {
      byType.putIfAbsent(entry.objectType, () => []).add(entry);
    }
    final types = byType.keys.toList()..sort();

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      children: [
        for (final type in types) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(12.0, 8.0, 12.0, 2.0),
            child: Text(
              type,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          for (final entry in byType[type]!)
            _ObjectTile(entry: entry, onOpenInTab: widget.onOpenInTab),
        ],
      ],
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
              onPressed: _openRuntime,
              icon: const Icon(Icons.folder_open),
              label: Text(t('open_runtime')),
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
            onOpenInTab: widget.onOpenInTab,
          ),
        ],
      ),
    );
  }
}

/// Thin status strip reflecting the RuntimeLoader state. Read-only: it only
/// reports whether a Runtime is being loaded, is loaded, or failed validation.
class _LoaderStatusStrip extends StatelessWidget {
  const _LoaderStatusStrip();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = LocalizationService.instance.t;
    final loader = RuntimeLoaderService.instance;

    return ListenableBuilder(
      listenable: loader,
      builder: (context, _) {
        final (String? text, Color color) = switch (loader.status) {
          RuntimeLoadStatus.loading => (
              t('runtime_loading'),
              theme.colorScheme.primary,
            ),
          RuntimeLoadStatus.error => (
              t('runtime_load_failed'),
              theme.colorScheme.error,
            ),
          RuntimeLoadStatus.loaded => (
              '${loader.index.length} ${t('runtime_objects')}',
              theme.colorScheme.primary,
            ),
          RuntimeLoadStatus.none => (null, theme.colorScheme.primary),
        };
        if (text == null) return const SizedBox.shrink();
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12.0, 4.0, 12.0, 6.0),
          child: Row(
            children: [
              Icon(
                loader.status == RuntimeLoadStatus.error
                    ? Icons.error_outline
                    : Icons.info_outline,
                size: 13,
                color: color,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  text,
                  style: theme.textTheme.labelSmall?.copyWith(color: color),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A small selectable chip used to switch between the Objects and Folders
/// views of a loaded Runtime.
class _ExplorerViewChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _ExplorerViewChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4.0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colorScheme.secondaryContainer
              : Colors.transparent,
          borderRadius: BorderRadius.circular(4.0),
        ),
        child: Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: isSelected
                ? theme.colorScheme.onSecondaryContainer
                : theme.colorScheme.onSurfaceVariant,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}

/// A single Runtime Object from the loader index. Tapping it selects and
/// previews its Markdown file in the Workbench; double-tapping opens it in a
/// new center tab.
class _ObjectTile extends StatelessWidget {
  final RuntimeIndexEntry entry;
  final ValueChanged<File>? onOpenInTab;

  const _ObjectTile({required this.entry, this.onOpenInTab});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final service = RuntimeFolderService.instance;
    final root = service.rootPath;
    return GestureDetector(
      onDoubleTap: () {
        if (root == null || root.isEmpty) return;
        onOpenInTab?.call(File('$root/${entry.relativePath}'));
      },
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12.0),
          leading: Icon(
            Icons.description_outlined,
            size: 18,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          title: Text(
            entry.id,
            style: theme.textTheme.bodySmall,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            entry.relativePath,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          onTap: () {
            if (root == null || root.isEmpty) return;
            final file = File('$root/${entry.relativePath}');
            service.selectFile(file);
            MarkdownPreviewService.instance.open(file);
          },
        ),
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
///
/// Markdown files single-click to preview and double-click to open in a new
/// center tab ([onOpenInTab]).
class RuntimeTreeNode extends StatefulWidget {
  final RuntimeFolderService service;
  final RuntimeFolderEntry entry;
  final bool isRoot;

  /// Directory paths expanded by the parent, when in controlled mode.
  final Set<String>? expandedPaths;

  /// Called with the toggled directory path, when in controlled mode.
  final ValueChanged<String>? onToggle;

  /// Called when a Markdown file is double-clicked, to open it in a new tab.
  final ValueChanged<File>? onOpenInTab;

  const RuntimeTreeNode({
    super.key,
    required this.service,
    required this.entry,
    this.isRoot = false,
    this.expandedPaths,
    this.onToggle,
    this.onOpenInTab,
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
        GestureDetector(
          onDoubleTap: widget.entry.isMarkdown
              ? () => widget.onOpenInTab?.call(File(widget.entry.path))
              : null,
          child: Material(
            type: MaterialType.transparency,
            child: ListTile(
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
                    onOpenInTab: widget.onOpenInTab,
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
