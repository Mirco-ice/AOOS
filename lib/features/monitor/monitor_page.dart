import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../runtime/runtime.dart';
import '../../shared/framework/page_controller.dart';

class MonitorPage extends StatefulWidget {
  const MonitorPage({super.key});

  @override
  State<MonitorPage> createState() => _MonitorPageState();
}

class _MonitorPageState extends State<MonitorPage> with PageControllerMixin {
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
        const SnackBar(content: Text('New monitor item'), duration: Duration(seconds: 1)),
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
    final allObjs = service.objects;

    final totalCount = allObjs.length;
    final activeCount = allObjs.where((o) => o.status == RuntimeObjectStatus.active).length;
    final pendingCount = allObjs.where((o) => o.status == RuntimeObjectStatus.pending).length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'System Monitor',
            style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 24),

          Row(
            children: [
              Expanded(
                child: _StatusCard(
                  title: 'Total Objects',
                  value: totalCount.toString(),
                  icon: Icons.inventory_2,
                  color: Colors.blue,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _StatusCard(
                  title: 'Active',
                  value: activeCount.toString(),
                  icon: Icons.check_circle,
                  color: Colors.green,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _StatusCard(
                  title: 'Pending',
                  value: pendingCount.toString(),
                  icon: Icons.schedule,
                  color: Colors.orange,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Memory',
                    style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 12),
                  _ProgressBar(label: 'Heap Used', value: 0.65, color: Colors.blue),
                  _ProgressBar(label: 'RSS', value: 0.48, color: Colors.green),
                  _ProgressBar(label: 'Cache', value: 0.32, color: Colors.orange),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Background Jobs',
                    style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 12),
                  _JobItem(
                    name: 'Object Sync',
                    status: 'Running',
                    progress: 0.75,
                    statusColor: Colors.green,
                  ),
                  _JobItem(
                    name: 'Index Rebuild',
                    status: 'Queued',
                    progress: 0.0,
                    statusColor: Colors.orange,
                  ),
                  _JobItem(
                    name: 'Cleanup Task',
                    status: 'Idle',
                    progress: 1.0,
                    statusColor: Colors.teal,
                  ),
                  _JobItem(
                    name: 'Log Rotation',
                    status: 'Running',
                    progress: 0.42,
                    statusColor: Colors.green,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatusCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Icon(icon, size: 40, color: color),
            const SizedBox(height: 8),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  final String label;
  final double value;
  final Color color;

  const _ProgressBar({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: Theme.of(context).textTheme.bodySmall),
              Text('${(value * 100).toInt()}%', style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: value,
            minHeight: 6,
            color: color,
            backgroundColor: color.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(3),
          ),
        ],
      ),
    );
  }
}

class _JobItem extends StatelessWidget {
  final String name;
  final String status;
  final double progress;
  final Color statusColor;

  const _JobItem({
    required this.name,
    required this.status,
    required this.progress,
    required this.statusColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(name, style: Theme.of(context).textTheme.bodyMedium),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8.0),
                  border: Border.all(color: statusColor, width: 1.0),
                ),
                child: Text(
                  status,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: statusColor,
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: progress,
            minHeight: 4,
            color: statusColor,
            backgroundColor: statusColor.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(2),
          ),
        ],
      ),
    );
  }
}