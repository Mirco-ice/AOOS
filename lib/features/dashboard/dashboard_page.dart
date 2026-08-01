import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../runtime/runtime.dart';
import '../../shared/framework/page_controller.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> with PageControllerMixin {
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
        const SnackBar(content: Text('New item'), duration: Duration(seconds: 1)),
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
    final countByType = service.countByType;

    if (service.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Runtime Overview',
            style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 24),

          // Stat cards row
          Row(
            children: [
              _StatCard(
                icon: Icons.category_outlined,
                label: 'Total Objects',
                value: service.totalCount.toString(),
                color: theme.colorScheme.primary,
                flex: 1,
              ),
              const SizedBox(width: 12),
              _StatCard(
                icon: Icons.check_circle_outline,
                label: 'Active',
                value: service.activeCount.toString(),
                color: Colors.green,
                flex: 1,
              ),
              const SizedBox(width: 12),
              _StatCard(
                icon: Icons.schedule_outlined,
                label: 'Pending',
                value: service.pendingCount.toString(),
                color: Colors.orange,
                flex: 1,
              ),
              const SizedBox(width: 12),
              _StatCard(
                icon: Icons.done_all_outlined,
                label: 'Completed',
                value: service.completedCount.toString(),
                color: Colors.teal,
                flex: 1,
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Type breakdown
          Text(
            'Objects by Type',
            style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 12),
          ...countByType.entries.map(
            (entry) => Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: _TypeBar(
                type: entry.key,
                count: entry.value,
                total: service.totalCount,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final int flex;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.flex,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      flex: flex,
      child: Container(
        padding: const EdgeInsets.all(16.0),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8.0),
        ),
        child: Column(
          children: [
            Icon(icon, size: 32, color: color),
            const SizedBox(height: 8),
            Text(
              value,
              style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _TypeBar extends StatelessWidget {
  final RuntimeObjectType type;
  final int count;
  final int total;

  const _TypeBar({
    required this.type,
    required this.count,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final percentage = total > 0 ? count / total : 0.0;

    return Row(
      children: [
        SizedBox(
          width: 120,
          child: Text(
            type.name.toUpperCase(),
            style: theme.textTheme.bodySmall,
          ),
        ),
        Expanded(
          child: LinearProgressIndicator(
            value: percentage,
            minHeight: 8,
            borderRadius: BorderRadius.circular(4.0),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          '$count',
          style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
      ],
    );
  }
}