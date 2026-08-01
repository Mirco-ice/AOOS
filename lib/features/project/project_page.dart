import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../runtime/runtime.dart';
import '../../shared/framework/page_controller.dart';

class ProjectPage extends StatefulWidget {
  const ProjectPage({super.key});

  @override
  State<ProjectPage> createState() => _ProjectPageState();
}

class _ProjectPageState extends State<ProjectPage> with PageControllerMixin {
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
        const SnackBar(content: Text('New project'), duration: Duration(seconds: 1)),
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
    var projects = service.getByType(RuntimeObjectType.project);

    if (_searchQuery.isNotEmpty) {
      projects = projects
          .where((p) =>
              p.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              p.id.toLowerCase().contains(_searchQuery.toLowerCase()))
          .toList();
    }

    if (_statusFilter != null) {
      projects = projects.where((p) => p.status == _statusFilter).toList();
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
                'Projects',
                style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              Text(
                '${projects.length} projects',
                style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.secondary,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          TextField(
            decoration: InputDecoration(
              hintText: 'Search projects...',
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
                label: 'Pending',
                isSelected: _statusFilter == RuntimeObjectStatus.pending,
                onTap: () => setState(() => _statusFilter = RuntimeObjectStatus.pending),
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (projects.isEmpty)
            Center(
              child: Column(
                children: [
                  Icon(
                    Icons.folder_outlined,
                    size: 64,
                    color: theme.colorScheme.secondary,
                  ),
                  const SizedBox(height: 16),
                  Text('No projects found', style: theme.textTheme.bodyLarge),
                ],
              ),
            )
          else
            ...projects.map(
              (obj) => Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: _ProjectCard(object: obj),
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

class _ProjectCard extends StatelessWidget {
  final RuntimeObject object;

  const _ProjectCard({required this.object});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final service = context.watch<RuntimeService>();
    final isSelected = service.selectedObject?.id == object.id;

    return Card(
      elevation: isSelected ? 4 : 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: ListTile(
        leading: Icon(
          Icons.folder,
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
            Text('Budget: ${object.metadata['budget'] ?? 'N/A'}'),
            Text('Milestone: ${object.metadata['milestone'] ?? 'N/A'}'),
          ],
        ),
        trailing: _StatusChip(status: object.status),
        selected: isSelected,
        selectedTileColor: theme.colorScheme.primaryContainer,
        onTap: () {
          service.selectObject(isSelected ? null : object);
        },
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