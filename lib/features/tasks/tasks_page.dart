import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../runtime/runtime.dart';

class TasksPage extends StatelessWidget {
  const TasksPage({super.key});

  @override
  Widget build(BuildContext context) {
    final service = context.watch<RuntimeService>();
    final theme = Theme.of(context);
    final taskObjects = service.getByType(RuntimeObjectType.task);

    if (service.isLoading) {
      return const Center(child: CircularProgressIndicator());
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
                'Tasks',
                style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              Text(
                '${taskObjects.length} tasks',
                style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.secondary,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Filter chips
          Wrap(
            spacing: 8.0,
            children: [
              _FilterChip(label: 'All', count: taskObjects.length),
              _FilterChip(
                label: 'Active',
                count: taskObjects
                    .where((t) => t.status == RuntimeObjectStatus.active)
                    .length,
              ),
              _FilterChip(
                label: 'Pending',
                count: taskObjects
                    .where((t) => t.status == RuntimeObjectStatus.pending)
                    .length,
              ),
              _FilterChip(
                label: 'Completed',
                count: taskObjects
                    .where((t) => t.status == RuntimeObjectStatus.completed)
                    .length,
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (taskObjects.isEmpty)
            Center(
              child: Column(
                children: [
                  Icon(
                    Icons.checklist_outlined,
                    size: 64,
                    color: theme.colorScheme.secondary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No tasks found',
                    style: theme.textTheme.bodyLarge,
                  ),
                ],
              ),
            )
          else
            ...taskObjects.map(
              (obj) => Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: _TaskCard(object: obj),
              ),
            ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final int count;

  const _FilterChip({required this.label, required this.count});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Chip(
      label: Text('$label ($count)'),
      visualDensity: VisualDensity.compact,
      backgroundColor: theme.colorScheme.surfaceContainerHighest,
    );
  }
}

class _TaskCard extends StatelessWidget {
  final RuntimeObject object;

  const _TaskCard({required this.object});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final service = context.watch<RuntimeService>();
    final isSelected = service.selectedObject?.id == object.id;

    String priority = object.metadata['priority'] ?? 'normal';
    IconData priorityIcon;
    Color priorityColor;

    switch (priority) {
      case 'high':
        priorityIcon = Icons.arrow_upward;
        priorityColor = Colors.red;
        break;
      case 'low':
        priorityIcon = Icons.arrow_downward;
        priorityColor = Colors.blue;
        break;
      default:
        priorityIcon = Icons.remove;
        priorityColor = Colors.orange;
    }

    return ListTile(
      leading: Icon(
        object.status == RuntimeObjectStatus.completed
            ? Icons.check_circle
            : Icons.radio_button_unchecked,
        color: object.status == RuntimeObjectStatus.completed
            ? Colors.green
            : theme.colorScheme.primary,
        size: 28,
      ),
      title: Text(
        object.title,
        style: theme.textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.bold,
              decoration: object.status == RuntimeObjectStatus.completed
                  ? TextDecoration.lineThrough
                  : null,
            ),
      ),
      subtitle: Row(
        children: [
          Icon(priorityIcon, size: 16, color: priorityColor),
          const SizedBox(width: 4),
          Text(priority.toUpperCase()),
          const SizedBox(width: 12),
          Text('Assignee: ${object.metadata['assignee'] ?? 'Unassigned'}'),
        ],
      ),
      trailing: _StatusChip(status: object.status),
      selected: isSelected,
      selectedTileColor: theme.colorScheme.primaryContainer,
      onTap: () {
        service.selectObject(isSelected ? null : object);
      },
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
        break;
      case RuntimeObjectStatus.inactive:
        color = Colors.red;
        label = 'Inactive';
        break;
      case RuntimeObjectStatus.pending:
        color = Colors.orange;
        label = 'Pending';
        break;
      case RuntimeObjectStatus.completed:
        color = Colors.teal;
        label = 'Done';
        break;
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