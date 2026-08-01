import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../runtime/runtime.dart';
import '../../shared/framework/page_controller.dart';
import '../../shared/widgets/breadcrumb.dart';
import '../../shared/widgets/state_widgets.dart';
import '../../shared/widgets/object_context_menu.dart';

class RuntimePage extends StatefulWidget {
  const RuntimePage({super.key});

  @override
  State<RuntimePage> createState() => _RuntimePageState();
}

class _RuntimePageState extends State<RuntimePage> with WidgetsBindingObserver, PageControllerMixin {
  final FocusNode _searchFocus = FocusNode();
  bool _showSearchBar = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _searchFocus.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeMetrics() {}

  @override
  void onRefresh() {
    if (mounted) {
      context.read<RuntimeService>().load();
    }
  }

  @override
  bool executeCommand(String commandId, {dynamic argument}) {
    switch (commandId) {
      case 'search':
        setState(() => _showSearchBar = !_showSearchBar);
        return true;
      case 'new':
        _onNew();
        return true;
      case 'delete':
        _onDelete();
        return true;
      case 'edit':
        _onEdit();
        return true;
      default:
        return false;
    }
  }

  void _onNew() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('New runtime object'), duration: Duration(seconds: 1)),
      );
    }
  }

  void _onDelete() {
    if (mounted) {
      final service = context.read<RuntimeService>();
      if (service.selectedObject != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delete ${service.selectedObject!.title}'), duration: const Duration(seconds: 1)),
        );
      }
    }
  }

  void _onEdit() {
    if (mounted) {
      final service = context.read<RuntimeService>();
      if (service.selectedObject != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Edit ${service.selectedObject!.title}'), duration: const Duration(seconds: 1)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = context.watch<RuntimeService>();
    final theme = Theme.of(context);

    if (service.isLoading) {
      return const LoadingState(message: 'Loading runtime objects...');
    }

    if (service.error != null) {
      return ErrorState(
        message: service.error!,
        onRetry: () => service.load(),
      );
    }

    // Use pre-filtered + sorted objects from the selection service.
    final objects = service.filteredObjects;

    final breadcrumbs = <BreadcrumbItem>[
      const BreadcrumbItem(label: 'Runtime', icon: Icons.home_outlined),
    ];
    // Read current type/status from a local tracking mechanism.
    // Since we moved filter state into RuntimeSelectionService but don't have
    // public getters for the dropdowns, we use local state only for the
    // dropdown value display (not for data filtering).

    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: theme.colorScheme.outlineVariant,
                width: 1,
              ),
            ),
          ),
          child: Breadcrumb(
            items: breadcrumbs,
            onTap: (item) {
              setState(() {
                // breadcrumb navigation can clear filters in future.
              });
            },
          ),
        ),

        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Runtime Objects',
                      style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    Row(
                      children: [
                        if (service.hasMultiSelection)
                          Padding(
                            padding: const EdgeInsets.only(right: 12.0),
                            child: Text(
                              '${service.selectedIds.length} selected',
                              style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                          ),
                        Text(
                          '${objects.length} / ${service.totalCount}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.secondary,
                              ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                if (_showSearchBar) ...[
                  TextField(
                    focusNode: _searchFocus,
                    decoration: InputDecoration(
                      hintText: 'Search objects...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          service.setSearchQuery('');
                          setState(() {
                            _showSearchBar = false;
                          });
                          _searchFocus.unfocus();
                        },
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8.0),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    onChanged: (value) {
                      service.setSearchQuery(value);
                    },
                  ),
                  const SizedBox(height: 12),
                ],

                Row(
                  children: [
                    Expanded(child: _buildStatusFilter()),
                    const SizedBox(width: 12),
                    Expanded(child: _buildTypeFilter()),
                    const SizedBox(width: 12),
                    Expanded(child: _buildSortDropdown()),
                  ],
                ),
                const SizedBox(height: 16),

                if (objects.isEmpty)
                  EmptyState(
                    icon: Icons.search_off_outlined,
                    title: 'No objects found',
                    subtitle: 'Try adjusting your filters or search query',
                  )
                else
                  ...objects.map(
                    (obj) => Padding(
                      padding: const EdgeInsets.only(bottom: 4.0),
                      child: _ObjectTileWithHandlers(object: obj),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusFilter() {
    return DropdownButton<RuntimeObjectStatus?>(
      value: null,
      isExpanded: true,
      hint: const Text('Status'),
      items: const [
        DropdownMenuItem(value: null, child: Text('All')),
        DropdownMenuItem(value: RuntimeObjectStatus.active, child: Text('Active')),
        DropdownMenuItem(value: RuntimeObjectStatus.pending, child: Text('Pending')),
        DropdownMenuItem(value: RuntimeObjectStatus.inactive, child: Text('Inactive')),
        DropdownMenuItem(
          value: RuntimeObjectStatus.completed,
          child: Text('Completed'),
        ),
      ],
      onChanged: (v) {
        final service = context.read<RuntimeService>();
        service.setStatusFilter(v);
        setState(() {});
      },
      underline: Container(
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).colorScheme.outline),
          borderRadius: BorderRadius.circular(8.0),
        ),
      ),
    );
  }

  Widget _buildTypeFilter() {
    return DropdownButton<RuntimeObjectType?>(
      value: null,
      isExpanded: true,
      hint: const Text('Type'),
      items: [
        const DropdownMenuItem(value: null, child: Text('All')),
        ...RuntimeObjectType.values.map(
          (t) => DropdownMenuItem(
            value: t,
            child: Text(t.name[0].toUpperCase() + t.name.substring(1)),
          ),
        ),
      ],
      onChanged: (v) {
        final service = context.read<RuntimeService>();
        service.setTypeFilter(v);
        setState(() {});
      },
      underline: Container(
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).colorScheme.outline),
          borderRadius: BorderRadius.circular(8.0),
        ),
      ),
    );
  }

  Widget _buildSortDropdown() {
    return DropdownButton<RuntimeSortOption>(
      value: RuntimeSortOption.nameAsc,
      isExpanded: true,
      hint: const Text('Sort'),
      items: const [
        DropdownMenuItem(value: RuntimeSortOption.nameAsc, child: Text('Name A-Z')),
        DropdownMenuItem(value: RuntimeSortOption.nameDesc, child: Text('Name Z-A')),
        DropdownMenuItem(value: RuntimeSortOption.dateAsc, child: Text('Oldest')),
        DropdownMenuItem(value: RuntimeSortOption.dateDesc, child: Text('Newest')),
      ],
      onChanged: (v) {
        if (v != null) {
          final service = context.read<RuntimeService>();
          service.setSortOption(v);
          setState(() {});
        }
      },
      underline: Container(
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).colorScheme.outline),
          borderRadius: BorderRadius.circular(8.0),
        ),
      ),
    );
  }
}

class _ObjectTileWithHandlers extends StatelessWidget {
  final RuntimeObject object;

  const _ObjectTileWithHandlers({required this.object});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        context.read<RuntimeService>().selectObject(object);
      },
      onDoubleTap: () {
        final obj = context.read<RuntimeService>().selectedObject;
        if (obj != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Detail panel for: ${obj.title}'),
              duration: const Duration(seconds: 1),
              behavior: SnackBarBehavior.floating,
              action: SnackBarAction(label: 'OK', onPressed: () {}),
            ),
          );
        }
      },
      onSecondaryTapDown: (details) {
        context.read<RuntimeService>().selectObject(object);
        ObjectContextMenu.show(
          context: context,
          entryName: object.title,
          position: details.globalPosition,
          onAction: (action) {
            switch (action) {
              case 'open':
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Opening ${object.title}...'),
                    duration: const Duration(seconds: 1),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
                break;
              case 'rename':
                _showRenameDialog(context);
                break;
              case 'delete':
                _confirmDelete(context);
                break;
              case 'duplicate':
                _handleDuplicate(context);
                break;
              case 'properties':
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Properties of: ${object.title}'),
                    duration: const Duration(seconds: 1),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
                break;
            }
          },
        );
      },
      child: _ObjectTile(object: object),
    );
  }

  void _showRenameDialog(BuildContext context) {
    final controller = TextEditingController(text: object.title);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'New name'),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              final newName = controller.text.trim();
              if (newName.isNotEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Renamed to "$newName"'),
                    duration: const Duration(seconds: 1),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
              Navigator.pop(ctx);
            },
            child: const Text('Rename'),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Object'),
        content: Text('Are you sure you want to delete "${object.title}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              context.read<RuntimeService>().removeObject(object.id);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Deleted "${object.title}"'),
                  duration: const Duration(seconds: 1),
                  behavior: SnackBarBehavior.floating,
                ),
              );
              Navigator.pop(ctx);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _handleDuplicate(BuildContext context) {
    final copy = RuntimeObject(
      id: '${object.id}_copy_${DateTime.now().millisecondsSinceEpoch}',
      type: object.type,
      title: '${object.title} (Copy)',
      status: object.status,
      createdAt: DateTime.now(),
      metadata: Map.of(object.metadata),
    );
    context.read<RuntimeService>().addObject(copy);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Duplicated "${object.title}"'),
        duration: const Duration(seconds: 1),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

class _ObjectTile extends StatelessWidget {
  final RuntimeObject object;

  const _ObjectTile({required this.object});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final service = context.watch<RuntimeService>();
    final isSelected = service.isSelected(object.id);

    IconData icon;
    switch (object.type) {
      case RuntimeObjectType.board:
        icon = Icons.memory;
      case RuntimeObjectType.department:
        icon = Icons.business;
      case RuntimeObjectType.project:
        icon = Icons.folder;
      case RuntimeObjectType.agent:
        icon = Icons.smart_toy;
      case RuntimeObjectType.task:
        icon = Icons.task;
      case RuntimeObjectType.knowledge:
        icon = Icons.menu_book;
      case RuntimeObjectType.observation:
        icon = Icons.visibility;
      case RuntimeObjectType.decision:
        icon = Icons.rule;
      case RuntimeObjectType.document:
        icon = Icons.description;
    }

    return Card(
      elevation: isSelected ? 3 : 0,
      color: isSelected ? theme.colorScheme.primaryContainer : null,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: ListTile(
        leading: Icon(icon, color: isSelected ? theme.colorScheme.primary : theme.colorScheme.secondary),
        title: Text(
          object.title,
          style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
        ),
        subtitle: Text('ID: ${object.id}'),
        trailing: _StatusChip(status: object.status),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final RuntimeObjectStatus status;

  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Color color;
    String label;

    switch (status) {
      case RuntimeObjectStatus.active:
        color = Colors.green;
        label = 'Active';
      case RuntimeObjectStatus.inactive:
        color = Colors.red;
        label = 'Inactive';
      case RuntimeObjectStatus.pending:
        color = Colors.orange;
        label = 'Pending';
      case RuntimeObjectStatus.completed:
        color = Colors.teal;
        label = 'Completed';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: color, width: 1.0),
      ),
      child: Text(
        label,
        style: theme.textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
            ),
      ),
    );
  }
}