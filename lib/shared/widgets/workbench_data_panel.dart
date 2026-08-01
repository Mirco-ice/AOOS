import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../runtime/runtime_service.dart';
import '../localization/localization_service.dart';
import '../services/workflow_service.dart';

/// MIDDLE panel: Workbench Control Panel
/// Collects Department, Task and Model inputs and dispatches execution
/// through the AgentAdapter bridge. No Runtime modification.
class WorkbenchDataPanel extends StatefulWidget {
  const WorkbenchDataPanel({super.key});

  @override
  State<WorkbenchDataPanel> createState() => _WorkbenchDataPanelState();
}

class _WorkbenchDataPanelState extends State<WorkbenchDataPanel> {
  static const _models = ['gpt-4o', 'claude-3-5-sonnet', 'deepseek-v3'];

  String? _selectedDepartment;
  String? _selectedModel;
  final TextEditingController _taskController = TextEditingController();

  @override
  void dispose() {
    _taskController.dispose();
    super.dispose();
  }

  void _handleExecute() {
    WorkflowService.instance.execute(
      department: _selectedDepartment ?? '(not selected)',
      task: _taskController.text.trim(),
      model: _selectedModel ?? '(not selected)',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = LocalizationService.instance.t;
    final runtimeService = context.watch<RuntimeService>();

    // Filter directory entries from Runtime (e.g. "boards").
    final departments = runtimeService.entries
        .where((e) => e.isDirectory)
        .map((e) => e.name)
        .toList();

    return Container(
      width: 240,
      color: theme.colorScheme.surfaceDim,
      child: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Row(
              children: [
                Icon(
                  Icons.tune_outlined,
                  size: 16,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    t('control_panel'),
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

          // Department (connected to Runtime)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 4.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.business_outlined, size: 20),
                    const SizedBox(width: 6),
                    Text(
                      t('department'),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                DropdownButtonFormField<String>(
                  initialValue: _selectedDepartment,
                  hint: Text(t('select_department')),
                  items: departments.map((dept) {
                    return DropdownMenuItem(
                      value: dept,
                      child: Text(dept),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedDepartment = value;
                    });
                  },
                ),
              ],
            ),
          ),

          // Task (multiline)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 4.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.assignment_outlined, size: 20),
                    const SizedBox(width: 6),
                    Text(t('task'), style: theme.textTheme.bodyMedium),
                  ],
                ),
                const SizedBox(height: 4),
                TextField(
                  controller: _taskController,
                  maxLines: 4,
                  minLines: 2,
                  decoration: InputDecoration(
                    hintText: t('describe_task_hint'),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),

          // Model (dropdown)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 4.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.model_training_outlined, size: 20),
                    const SizedBox(width: 6),
                    Text(t('model'), style: theme.textTheme.bodyMedium),
                  ],
                ),
                const SizedBox(height: 4),
                DropdownButtonFormField<String>(
                  initialValue: _selectedModel,
                  hint: Text(t('select_model')),
                  items: _models.map((model) {
                    return DropdownMenuItem(
                      value: model,
                      child: Text(model),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedModel = value;
                    });
                  },
                ),
              ],
            ),
          ),

          const Divider(height: 1),

          // Execute (dispatches through the AgentAdapter bridge)
          ListTile(
            leading: Icon(Icons.play_arrow_outlined, size: 20, color: Colors.green),
            title: Text(t('execute')),
            onTap: _handleExecute,
          ),

          // Stop (disabled placeholder)
          ListTile(
            enabled: false,
            leading: Icon(Icons.stop_outlined, size: 20, color: Colors.red),
            title: Text(t('stop')),
          ),

          const Divider(height: 1),
        ],
      ),
    );
  }
}