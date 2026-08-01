import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../runtime/runtime.dart';
import '../../shared/framework/page_controller.dart';

class BoardPage extends StatefulWidget {
  const BoardPage({super.key});

  @override
  State<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState extends State<BoardPage> with PageControllerMixin {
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
    // Toggle search visibility - for now just show a SnackBar
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Search toggled'), duration: Duration(seconds: 1)),
      );
    }
  }

  void _onNew() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('New board'), duration: Duration(seconds: 1)),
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
    var boards = service.getByType(RuntimeObjectType.board);

    if (_searchQuery.isNotEmpty) {
      boards = boards
          .where((b) =>
              b.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              b.id.toLowerCase().contains(_searchQuery.toLowerCase()))
          .toList();
    }

    if (_statusFilter != null) {
      boards = boards.where((b) => b.status == _statusFilter).toList();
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
                'Boards',
                style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              Text(
                '${boards.length} boards',
                style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.secondary,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          TextField(
            decoration: InputDecoration(
              hintText: 'Search boards...',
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
              _FilterChip(
                label: 'Inactive',
                isSelected: _statusFilter == RuntimeObjectStatus.inactive,
                onTap: () => setState(() => _statusFilter = RuntimeObjectStatus.inactive),
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (boards.isEmpty)
            Center(
              child: Column(
                children: [
                  Icon(
                    Icons.memory_outlined,
                    size: 64,
                    color: theme.colorScheme.secondary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No boards found',
                    style: theme.textTheme.bodyLarge,
                  ),
                ],
              ),
            )
          else
            ...boards.map(
              (obj) => Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: _BoardCard(object: obj),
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

  const _FilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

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

class _BoardCard extends StatelessWidget {
  final RuntimeObject object;

  const _BoardCard({required this.object});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final service = context.watch<RuntimeService>();
    final isSelected = service.selectedObject?.id == object.id;

    return Card(
      elevation: isSelected ? 4 : 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: ExpansionTile(
        leading: Icon(
          Icons.memory,
          color: theme.colorScheme.primary,
          size: 32,
        ),
        title: Text(
          object.title,
          style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text('ID: ${object.id}'),
            Text('Owner: ${object.metadata['owner'] ?? 'Unknown'}'),
            Text('Capacity: ${object.metadata['capacity'] ?? 'N/A'}'),
          ],
        ),
        trailing: _StatusChip(status: object.status),
        onExpansionChanged: (expanded) {
          service.selectObject(expanded ? object : null);
        },
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Board Details',
                  style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 8),
                _DetailRow(label: 'ID', value: object.id),
                _DetailRow(label: 'Status', value: _statusText(object.status)),
                _DetailRow(label: 'Owner', value: object.metadata['owner']?.toString() ?? ''),
                _DetailRow(label: 'Capacity', value: object.metadata['capacity']?.toString() ?? ''),
                _DetailRow(
                  label: 'Created',
                  value: '${object.createdAt.year}-${_pad(object.createdAt.month)}-${_pad(object.createdAt.day)}',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _statusText(RuntimeObjectStatus status) {
    switch (status) {
      case RuntimeObjectStatus.active:
        return 'Active';
      case RuntimeObjectStatus.inactive:
        return 'Inactive';
      case RuntimeObjectStatus.pending:
        return 'Pending';
      case RuntimeObjectStatus.completed:
        return 'Completed';
    }
  }

  String _pad(int n) => n.toString().padLeft(2, '0');
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          Text(
            value,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
          ),
        ],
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