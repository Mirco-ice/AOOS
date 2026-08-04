import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../runtime/runtime.dart';
import '../../shared/framework/page_controller.dart';
import '../../shared/services/runtime_folder_service.dart';
import '../../shared/services/department_router.dart';

class DepartmentPage extends StatefulWidget {
  const DepartmentPage({super.key});

  @override
  State<DepartmentPage> createState() => _DepartmentPageState();
}

class _DepartmentPageState extends State<DepartmentPage> with PageControllerMixin {
  String _searchQuery = '';
  RuntimeObjectStatus? _statusFilter;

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
        _onSearch();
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

  void _onSearch() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Search toggled'), duration: Duration(seconds: 1)),
      );
    }
  }

  void _onNew() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('New department'), duration: Duration(seconds: 1)),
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
    final theme = Theme.of(context);
    final service = context.watch<RuntimeService>();
    var depts = service.getByType(RuntimeObjectType.department);

    if (_searchQuery.isNotEmpty) {
      depts = depts
          .where((d) =>
              d.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              d.id.toLowerCase().contains(_searchQuery.toLowerCase()))
          .toList();
    }

    if (_statusFilter != null) {
      depts = depts.where((d) => d.status == _statusFilter).toList();
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Departments',
                style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              Text(
                '${depts.length} departments',
                style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.secondary,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          TextField(
            decoration: InputDecoration(
              hintText: 'Search departments...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8.0),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
            ),
            onChanged: (value) {
              setState(() {
                _searchQuery = value;
              });
            },
          ),
          const SizedBox(height: 12),

          Wrap(
            spacing: 8.0,
            children: [
              _FilterChip(
                label: 'All',
                isSelected: _statusFilter == null,
                onTap: () => setState(() => _statusFilter = null),
              ),
              _FilterChip(
                label: 'Active',
                isSelected: _statusFilter == RuntimeObjectStatus.active,
                onTap: () => setState(() => _statusFilter = RuntimeObjectStatus.active),
              ),
              _FilterChip(
                label: 'Inactive',
                isSelected: _statusFilter == RuntimeObjectStatus.inactive,
                onTap: () => setState(() => _statusFilter = RuntimeObjectStatus.inactive),
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (depts.isEmpty)
            Center(
              child: Column(
                children: [
                  Icon(
                    Icons.business_outlined,
                    size: 64,
                    color: theme.colorScheme.secondary,
                  ),
                  const SizedBox(height: 16),
                  Text('No departments found', style: theme.textTheme.bodyLarge),
                ],
              ),
            )
          else
            ...depts.map(
              (obj) => Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: _DepartmentCard(object: obj, department: obj.title),
              ),
            ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterChip({required this.label, required this.isSelected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onTap(),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _DepartmentCard extends StatelessWidget {
  final RuntimeObject object;
  final String department;

  const _DepartmentCard({required this.object, required this.department});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final service = context.watch<RuntimeService>();
    final isSelected = service.selectedObject?.id == object.id;

    return FutureBuilder<bool>(
      future: _checkWorkspaceExists(department),
      builder: (context, snapshot) {
        final workspaceExists = snapshot.data ?? true;
        
        return ListTile(
          leading: Icon(
            Icons.business,
            color: theme.colorScheme.primary,
            size: 32,
          ),
          title: Text(
            object.title,
            style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Text('Head: ${object.metadata['head'] ?? 'Unknown'}'),
              Text('Members: ${object.metadata['members'] ?? 0}'),
              if (!workspaceExists) ...[
                const SizedBox(height: 4),
                Text(
                  'Workspace will be created when you open this department',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ],
          ),
          trailing: _StatusChip(status: object.status),
          selected: isSelected,
          selectedTileColor: theme.colorScheme.primaryContainer,
          onTap: workspaceExists
              ? () {
                  service.selectObject(object);
                  context.read<RuntimeFolderService>().selectDepartment(object.title);
                  // Navigation handled by WorkspaceLayout tabs
                }
              : null,
        );
      },
    );
  }

  Future<bool> _checkWorkspaceExists(String department) async {
    return DepartmentRouter().workspaceExists(department);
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
