import 'package:flutter/material.dart';
import '../localization/localization_service.dart';
import '../models/mission.dart';
import '../services/department_snapshot_service.dart';
import '../services/markdown_preview_service.dart';
import '../services/mission_service.dart';
import '../services/ollama_adapter.dart';
import '../services/runtime_folder_service.dart';
import '../services/runtime_loader.dart';
import '../services/workflow_service.dart';

/// CENTER panel: Conversation Workspace (primary).
/// The chairman communicates with the Agent here, like a chat interface.
class WorkspacePanel extends StatefulWidget {
  const WorkspacePanel({super.key});

  @override
  State<WorkspacePanel> createState() => _WorkspacePanelState();
}

class _WorkspacePanelState extends State<WorkspacePanel> {
  final TextEditingController _inputController = TextEditingController();
  final List<_ConversationEntry> _entries = [];
  final OllamaAdapter _ollamaAdapter = OllamaAdapter();

  List<String> _models = [];
  String? _selectedDepartment;
  String? _selectedModel;
  bool _awaitingAgent = false;

  // Collapsible panel state. Defaults: Boot Log and Runtime Status expanded,
  // Markdown Preview collapsed. The user's collapses are preserved across
  // executions; only opening a Markdown re-expands the preview.
  bool _bootLogExpanded = true;
  bool _statusExpanded = true;
  bool _previewExpanded = false;

  @override
  void initState() {
    super.initState();
    WorkflowService.instance.addListener(_onWorkflowChanged);
    RuntimeFolderService.instance.addListener(_onRuntimeFolderChanged);
    MarkdownPreviewService.instance.addListener(_onPreviewChanged);
    _loadModels();
  }

  /// Keeps the local department mirror in sync with the Governance panel.
  void _onRuntimeFolderChanged() {
    if (!mounted) return;
    setState(() {
      _selectedDepartment = RuntimeFolderService.instance.selectedDepartment;
    });
    // Every Department owns a live `Current.md` snapshot. Create it
    // automatically when the Department workspace is opened.
    final department = RuntimeFolderService.instance.selectedDepartment;
    if (department != null && department.isNotEmpty) {
      DepartmentSnapshotService.instance.ensure(department);
    }
  }

  /// The Markdown Preview auto-expands when a document is opened and
  /// auto-collapses when it is closed. Manual collapses stay untouched.
  void _onPreviewChanged() {
    if (!mounted) return;
    final expanded = MarkdownPreviewService.instance.selectedFile != null;
    if (expanded != _previewExpanded) {
      setState(() => _previewExpanded = expanded);
    }
  }

  /// Loads the local models from Ollama into the Model dropdown.
  Future<void> _loadModels() async {
    final models = await _ollamaAdapter.fetchModels();
    if (!mounted) return;
    setState(() {
      _models = models;
      if (_selectedModel != null && !models.contains(_selectedModel)) {
        _selectedModel = null;
      }
    });
  }

  @override
  void dispose() {
    WorkflowService.instance.removeListener(_onWorkflowChanged);
    RuntimeFolderService.instance.removeListener(_onRuntimeFolderChanged);
    MarkdownPreviewService.instance.removeListener(_onPreviewChanged);
    _inputController.dispose();
    super.dispose();
  }

  /// When an execution completes (or is cancelled), freeze the Agent
  /// response in the history.
  void _onWorkflowChanged() {
    if (!mounted) return;
    final service = WorkflowService.instance;
    if (!service.running && service.markdown.isNotEmpty && _awaitingAgent) {
      setState(() {
        _entries.add(_ConversationEntry.agent(service.markdown));
        _awaitingAgent = false;
      });
    }
  }

  void _handleExecute() {
    if (WorkflowService.instance.isRunning) return;
    final folderService = RuntimeFolderService.instance;
    // Department lock: no boot, no Ollama, no report without a Department.
    final department = folderService.selectedDepartment;
    if (department == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(LocalizationService.instance.t(
            'please_select_department',
          )),
        ),
      );
      return;
    }
    final task = _inputController.text.trim();
    final model = _selectedModel ?? '(not selected)';

    setState(() {
      _entries.add(_ConversationEntry.user(
        task.isEmpty
            ? LocalizationService.instance.t('empty_task')
            : task,
      ));
      _awaitingAgent = true;
    });
    _inputController.clear();

    WorkflowService.instance.execute(
      department: department,
      task: task,
      model: model,
    );
  }

  /// Saves the latest Agent result to Runtime. Only enabled while a result
  /// is unsaved (see [WorkflowService.hasUnsavedResult]).
  ///
  /// A successful save updates the Department `Current.md` snapshot, moves the
  /// current Mission to Review and records the report path on the Mission.
  Future<void> _handleSave() async {
    await WorkflowService.instance.save();
    if (WorkflowService.instance.hasUnsavedResult) return; // save failed
    final department = RuntimeFolderService.instance.selectedDepartment;
    if (department == null) return;
    final mission = MissionService.instance.missionFor(department);
    if (mission == null) return;
    final reportPath = WorkflowService.instance.savedReportPath;

    await _updateDepartmentSnapshot(department, mission, reportPath);

    MissionService.instance.markReview(
      mission.id,
      reportPath,
    );
  }

  /// Updates the Department `Current.md` metadata after a successful save.
  /// Only the metadata changes; Current Focus and Notes are untouched.
  Future<void> _updateDepartmentSnapshot(
    String department,
    Mission mission,
    String reportPath,
  ) async {
    final reportName = reportPath.split(RegExp(r'[/\\]')).last;
    await DepartmentSnapshotService.instance.updateAfterSave(
      department: department,
      mission: mission.id,
      status: 'Review',
      latestReport: reportName,
      lastUpdated: DepartmentSnapshotService.timestamp(DateTime.now()),
    );
  }

  void _handleStop() {
    WorkflowService.instance.stopExecution();
  }

  /// Localized label for a Mission status. The Mission model itself stays
  /// language-neutral; translation happens at the presentation layer.
  String _missionStatusLabel(MissionStatus status) {
    return LocalizationService.instance.t('status_${status.name}');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      color: theme.colorScheme.surface,
      child: Column(
        children: [
          // Top of Workspace: Current Mission
          _buildMissionCard(theme),
          const Divider(height: 1),
          // Department + Model selectors
          ListenableBuilder(
            listenable: RuntimeFolderService.instance,
            builder: (context, _) => _buildSelectorBar(
              theme,
              RuntimeFolderService.instance.departments,
            ),
          ),
          const Divider(height: 1),
          // Runtime Boot Log: real boot record (NOT a debug console)
          _buildBootLog(theme),
          const Divider(height: 1),
          // Runtime Status: live execution status (NOT chat)
          _buildRuntimeStatus(theme),
          const Divider(height: 1),
          // Markdown Preview: read-only document browser preview
          _buildMarkdownPreview(theme),
          const Divider(height: 1),
          // Middle: conversation history
          Expanded(child: _buildConversation(theme)),
          // Bottom: input + Execute + Stop
          _buildInputArea(theme),
        ],
      ),
    );
  }

  /// Top bar with Department and Model selectors.
  Widget _buildSelectorBar(ThemeData theme, List<String> departments) {
    final t = LocalizationService.instance.t;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
      child: Row(
        children: [
          Icon(Icons.apartment_outlined, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Text(t('department'), style: theme.textTheme.bodyMedium),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButton<String>(
              value: departments.contains(_selectedDepartment)
                  ? _selectedDepartment
                  : null,
              hint: Text(t('select'), overflow: TextOverflow.ellipsis),
              isExpanded: true,
              isDense: true,
              items: departments.map((d) {
                return DropdownMenuItem(
                  value: d,
                  child: Text(d, overflow: TextOverflow.ellipsis),
                );
              }).toList(),
              onChanged: (value) =>
                  RuntimeFolderService.instance.selectDepartment(value),
            ),
          ),
          const SizedBox(width: 16),
          Icon(Icons.model_training_outlined, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Text(t('model'), style: theme.textTheme.bodyMedium),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButton<String>(
              value: _selectedModel,
              hint: Text(
                _models.isEmpty ? t('no_local_models') : t('select'),
                overflow: TextOverflow.ellipsis,
              ),
              isExpanded: true,
              isDense: true,
              items: _models.map((m) {
                return DropdownMenuItem(
                  value: m,
                  child: Text(m, overflow: TextOverflow.ellipsis),
                );
              }).toList(),
              onChanged: _models.isEmpty
                  ? null
                  : (value) => setState(() => _selectedModel = value),
            ),
          ),
        ],
      ),
    );
  }

  /// Top of Workspace: the Current Mission.
  ///
  /// Board mode: lets the Board choose the target Department for the next
  /// Mission and completes a Mission that is in Review.
  /// Department mode: shows the Mission assigned to the selected Department
  /// and lets the Department accept it (Assigned → Running).
  Widget _buildMissionCard(ThemeData theme) {
    final t = LocalizationService.instance.t;
    return ListenableBuilder(
      listenable: Listenable.merge([
        MissionService.instance,
        RuntimeFolderService.instance,
      ]),
      builder: (context, _) {
        final folderService = RuntimeFolderService.instance;
        final missionService = MissionService.instance;
        final mission = missionService.missionFor(
          folderService.selectedDepartment ?? '',
        );

        final Widget content;
        if (mission == null) {
          content = Text(
            LocalizationService.instance.t('no_mission_department'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          );
        } else {
          content = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _MissionField(label: t('mission'), value: mission.id),
              _MissionField(label: t('title'), value: mission.title),
              _MissionField(label: t('department'), value: mission.department),
              _MissionField(
                label: t('status'),
                value: _missionStatusLabel(mission.status),
              ),
              const SizedBox(height: 2),
              Text(
                t('description'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Text(mission.description, style: theme.textTheme.bodySmall),
              const SizedBox(height: 6),
              if (mission.status == MissionStatus.assigned)
                FilledButton.icon(
                  onPressed: () => missionService.acceptMission(mission.id),
                  icon: const Icon(Icons.play_arrow, size: 18),
                  label: Text(t('accept_mission')),
                ),
              if (mission.status == MissionStatus.running)
                Text(
                  t('running_prompt'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              if (mission.status == MissionStatus.review)
                Text(
                  t('saved_awaiting_review'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          );
        }

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
          color: theme.colorScheme.surfaceContainerLow,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.flag_outlined,
                    size: 14,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    t('current_mission'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              content,
            ],
          ),
        );
      },
    );
  }

  /// Runtime Boot Log panel.
  ///
  /// Shows the real boot record produced by the RuntimeLoader while
  /// executing the BootPlan. Every entry maps to a real document event:
  /// nothing is faked. Collapsible; the collapsed state survives executions.
  Widget _buildBootLog(ThemeData theme) {
    return ListenableBuilder(
      listenable: WorkflowService.instance,
      builder: (context, _) {
        final service = WorkflowService.instance;
        final t = LocalizationService.instance.t;
        final log = service.bootLog;
        final Widget body;
        if (log.isEmpty) {
          body = Text(
            t('no_boot_yet'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          );
        } else {
          body = ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 160),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: log.length,
              itemBuilder: (context, index) {
                return _BootLogLine(entry: log[index]);
              },
            ),
          );
        }
        return _CollapsibleSection(
          title: t('runtime_boot_log'),
          expanded: _bootLogExpanded,
          onToggle: () => setState(() => _bootLogExpanded = !_bootLogExpanded),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12.0, 4.0, 12.0, 8.0),
            child: body,
          ),
        );
      },
    );
  }

  /// Live Runtime execution status panel.
  ///
  /// Displays the Agent's current workflow: Runtime boot, current stage,
  /// current file, current department, current model and execution status.
  Widget _buildRuntimeStatus(ThemeData theme) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        WorkflowService.instance,
        RuntimeFolderService.instance,
        MissionService.instance,
      ]),
      builder: (context, _) {
        final service = WorkflowService.instance;
        final folderService = RuntimeFolderService.instance;
        final t = LocalizationService.instance.t;
        final currentMission = MissionService.instance.missionFor(
          folderService.selectedDepartment ?? '',
        );
        return _CollapsibleSection(
          title: t('runtime_status'),
          expanded: _statusExpanded,
          onToggle: () => setState(() => _statusExpanded = !_statusExpanded),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12.0, 4.0, 12.0, 8.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _StatusRow(
                  label: t('runtime_boot'),
                  value: service.bootCompleted
                      ? t('completed')
                      : (service.isRunning ? t('booting') : t('not_started')),
                ),
                _StatusRow(
                  label: t('current_stage'),
                  value: service.currentStage,
                ),
                _StatusRow(
                  label: t('current_file'),
                  value: service.currentRuntimeFile.isEmpty
                      ? '—'
                      : service.currentRuntimeFile,
                ),
                _StatusRow(
                  label: t('current_workspace'),
                  value: t('department_mode'),
                ),
                _StatusRow(
                  label: t('current_department'),
                  value: service.currentDepartment.isEmpty
                      ? (_selectedDepartment ?? '—')
                      : service.currentDepartment,
                ),
                _StatusRow(
                  label: t('current_mission'),
                  value: currentMission?.id ?? '—',
                ),
                _StatusRow(
                  label: t('mission_status'),
                  value: currentMission == null
                      ? '—'
                      : _missionStatusLabel(currentMission.status),
                ),
                _StatusRow(
                  label: t('board_count'),
                  value: '${folderService.boards.length}',
                ),
                _StatusRow(
                  label: t('department_count'),
                  value: '${folderService.departments.length}',
                ),
                _StatusRow(
                  label: t('current_model'),
                  value: _selectedModel ?? '—',
                ),
                _StatusRow(
                  label: t('unsaved_changes'),
                  value: service.hasUnsavedResult ? t('yes') : t('no'),
                ),
                _StatusRow(
                  label: t('execution_status'),
                  value: service.isRunning ? service.currentStage : t('idle'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Read-only Markdown Preview.
  ///
  /// Shows the document opened from the Runtime Explorer as plain, selectable
  /// Markdown text. No editing, no HTML rendering, no WebView, no AI.
  Widget _buildMarkdownPreview(ThemeData theme) {
    return ListenableBuilder(
      listenable: MarkdownPreviewService.instance,
      builder: (context, _) {
        final service = MarkdownPreviewService.instance;
        final t = LocalizationService.instance.t;
        final file = service.selectedFile;

        final Widget body;
        if (file == null) {
          body = Text(
            t('no_document_selected'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          );
        } else if (service.isLoading) {
          body = Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Text(t('loading')),
          );
        } else {
          body = SizedBox(
            height: 180,
            child: SingleChildScrollView(
              child: SelectableText(
                service.content.isEmpty
                    ? t('empty_document')
                    : service.content,
                style: theme.textTheme.bodySmall,
              ),
            ),
          );
        }

        return _CollapsibleSection(
          title: t('markdown_preview'),
          icon: Icons.description_outlined,
          expanded: _previewExpanded,
          onToggle: () => setState(() => _previewExpanded = !_previewExpanded),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12.0, 4.0, 12.0, 8.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (file != null) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          file.uri.pathSegments.last,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        onPressed: service.clear,
                        icon: const Icon(Icons.close, size: 16),
                        visualDensity: VisualDensity.compact,
                        tooltip: t('close_preview'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                ],
                body,
              ],
            ),
          ),
        );
      },
    );
  }

  /// Conversation history, newest at the bottom.
  Widget _buildConversation(ThemeData theme) {
    final t = LocalizationService.instance.t;
    final children = <Widget>[
      if (_entries.isEmpty && !_awaitingAgent)
        Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Text(
              t('start_conversation'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      if (_awaitingAgent)
        ListenableBuilder(
          listenable: WorkflowService.instance,
          builder: (context, _) {
            final service = WorkflowService.instance;
            final text = service.markdown.isNotEmpty
                ? service.markdown
                : service.streamLines.join('\n');
            return _MessageBubble(fromUser: false, text: text);
          },
        ),
      for (final entry in _entries.reversed)
        _MessageBubble(fromUser: entry.fromUser, text: entry.text),
    ];

    return ListView(
      reverse: true,
      padding: const EdgeInsets.all(12.0),
      children: children,
    );
  }

  /// Bottom input area with large input box, Execute and Stop buttons.
  Widget _buildInputArea(ThemeData theme) {
    final t = LocalizationService.instance.t;
    return Container(
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _inputController,
            minLines: 4,
            maxLines: 8,
            decoration: InputDecoration(
              hintText: t('type_message_hint'),
              border: const OutlineInputBorder(),
              alignLabelWithHint: true,
            ),
            textAlignVertical: TextAlignVertical.top,
          ),
          const SizedBox(height: 8),
          ListenableBuilder(
            listenable: WorkflowService.instance,
            builder: (context, _) {
              final service = WorkflowService.instance;
              final running = service.isRunning;
              // Save lights up only when the Agent has a result that has not
              // been saved yet, and grays out again once the save succeeds.
              final canSave = service.hasUnsavedResult && !running;
              return Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: running ? null : _handleExecute,
                      icon: const Icon(Icons.play_arrow),
                      label: Text(t('execute')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: canSave ? _handleSave : null,
                      icon: const Icon(Icons.save_outlined),
                      label: Text(t('save')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: running ? _handleStop : null,
                      icon: const Icon(Icons.stop),
                      label: Text(t('stop')),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// A collapsible panel header with an optional body.
///
/// Collapsed shows only the title row; expanded renders the [child] below it.
/// The chevron indicates the current state (▼ expanded / ▶ collapsed).
class _CollapsibleSection extends StatelessWidget {
  final String title;
  final bool expanded;
  final VoidCallback onToggle;
  final Widget child;
  final IconData? icon;

  const _CollapsibleSection({
    required this.title,
    required this.expanded,
    required this.onToggle,
    required this.child,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      color: theme.colorScheme.surfaceContainerLow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
              child: Row(
                children: [
                  Icon(
                    expanded ? Icons.expand_more : Icons.chevron_right,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  if (icon != null) ...[
                    const SizedBox(width: 4),
                    Icon(
                      icon,
                      size: 14,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                  const SizedBox(width: 6),
                  Text(
                    title,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (expanded) child,
        ],
      ),
    );
  }
}

/// A single line in the Runtime Boot Log.
class _BootLogLine extends StatelessWidget {
  final BootLogEntry entry;

  const _BootLogLine({required this.entry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = LocalizationService.instance.t;

    final String text;
    final Color? color;
    switch (entry.status) {
      case BootLogStatus.loading:
        text = t('boot_loading', [entry.document]);
        color = theme.colorScheme.primary;
      case BootLogStatus.loaded:
        text = t('loaded_doc', [entry.document]);
        color = theme.colorScheme.tertiary;
      case BootLogStatus.missing:
        text = t('missing_doc', [entry.document]);
        color = theme.colorScheme.error;
      case BootLogStatus.workspace:
        text = t('loading_workspace');
        color = theme.colorScheme.primary;
      case BootLogStatus.workspaceDone:
        text = t('loaded_workspace_files', ['${entry.loadedCount}']);
        color = theme.colorScheme.tertiary;
      case BootLogStatus.complete:
        text = t('boot_complete', ['${entry.loadedCount}']);
        color = null;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.0),
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: color,
          fontWeight: entry.status == BootLogStatus.complete
              ? FontWeight.bold
              : null,
        ),
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// A single label/value row in the Current Mission card.
class _MissionField extends StatelessWidget {
  final String label;
  final String value;

  const _MissionField({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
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

/// A single label/value row in the Runtime Status panel.
class _StatusRow extends StatelessWidget {
  final String label;
  final String value;

  const _StatusRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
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

/// A single message in the conversation history.
class _ConversationEntry {
  final bool fromUser;
  final String text;

  const _ConversationEntry.user(this.text) : fromUser = true;
  const _ConversationEntry.agent(this.text) : fromUser = false;
}

/// A chat-style message bubble.
class _MessageBubble extends StatelessWidget {
  final bool fromUser;
  final String text;

  const _MessageBubble({required this.fromUser, required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final displayText =
        text.isEmpty ? LocalizationService.instance.t('working') : text;
    return Align(
      alignment: fromUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 480),
        margin: const EdgeInsets.symmetric(vertical: 4.0),
        padding: const EdgeInsets.all(10.0),
        decoration: BoxDecoration(
          color: fromUser
              ? theme.colorScheme.primaryContainer
              : theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(10),
        ),
        child: SelectableText(displayText, style: theme.textTheme.bodySmall),
      ),
    );
  }
}
