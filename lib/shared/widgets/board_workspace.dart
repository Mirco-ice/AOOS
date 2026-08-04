import 'package:flutter/material.dart';
import '../localization/localization_service.dart';
import '../models/mission.dart';
import '../services/board_runtime_loader.dart';
import '../services/mission_service.dart';
import '../services/ollama_adapter.dart';
import '../services/runtime_folder_service.dart';
import 'conversation_bubble.dart';

/// CENTER panel for the Board Workspace.
///
/// The Board is a Decision Center, not an execution surface. The primary UI
/// is a Board Conversation with the AI; after the discussion the conversation
/// is summarized into a BOD (Board of Directors) draft, and only after
/// approval is a Mission created. The Board never executes a mission directly.
class BoardWorkspace extends StatefulWidget {
  /// Opens the conversation tab for [department] (PR53). Wired by
  /// [WorkspaceLayout] to its tab controller; without it the Board can only
  /// select a department, never navigate to its Workspace.
  final ValueChanged<String> onOpenDepartment;

  const BoardWorkspace({super.key, required this.onOpenDepartment});

  @override
  State<BoardWorkspace> createState() => _BoardWorkspaceState();
}

class _BoardWorkspaceState extends State<BoardWorkspace> {
  static const List<String> _priorities = ['low', 'normal', 'high'];

  final OllamaAdapter _adapter = OllamaAdapter();
  final BoardRuntimeLoader _runtimeLoader = BoardRuntimeLoader();
  final TextEditingController _inputController = TextEditingController();

  // Board Conversation
  final List<ConversationEntry> _entries = [];
  List<String> _models = [];
  String? _selectedModel;
  bool _discussing = false;
  String _streamingText = '';
  int _discussToken = 0;

  // BOD draft (in-memory only; no persistence in this PR)
  _BodDraft? _bodDraft;
  bool _bodGenerating = false;
  String _bodStream = '';
  int _bodCounter = 0;

  // Mission creation after BOD approval: BOD ID, Department, Priority only.
  String? _missionDepartment;
  String _missionPriority = 'normal';

  // Mission Assignment form (PR48): formal dispatch fields.
  final TextEditingController _assignTitleController = TextEditingController();
  final TextEditingController _assignDescriptionController =
      TextEditingController();
  String? _assignDepartment;

  // Mission Queue selection
  String? _selectedQueueMissionId;

  // Collapsible panel state
  bool _decisionsExpanded = true;
  bool _assignmentExpanded = true;
  bool _queueExpanded = true;
  bool _statusExpanded = false;

  @override
  void initState() {
    super.initState();
    _loadModels();
  }

  @override
  void dispose() {
    _inputController.dispose();
    _assignTitleController.dispose();
    _assignDescriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadModels() async {
    final models = await _adapter.fetchModels();
    if (!mounted) return;
    setState(() {
      _models = models;
      if (_selectedModel != null && !models.contains(_selectedModel)) {
        _selectedModel = null;
      }
    });
  }

  /// Sends the typed message to the AI and streams a reply. The Board talks
  /// with the AI; it does not execute a mission. The Runtime Context is
  /// booted from the filesystem and injected before every discussion.
  Future<void> _discuss() async {
    if (_discussing || _bodGenerating) return;
    final t = LocalizationService.instance.t;
    final message = _inputController.text.trim();
    if (message.isEmpty) return;
    final model = _selectedModel;
    if (model == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t('select_model_first'))),
      );
      return;
    }
    final runtimeContext = _runtimeLoader.build();
    final token = ++_discussToken;
    setState(() {
      _entries.add(ConversationEntry.user(message));
      _discussing = true;
      _streamingText = '';
      _inputController.clear();
    });
    final buffer = StringBuffer();
    await _adapter.chat(
      model: model,
      conversation: [
        for (final e in _entries)
          {'role': e.fromUser ? 'user' : 'assistant', 'content': e.text},
      ],
      runtimeContext: runtimeContext,
      onStream: (chunk) {
        if (!mounted || token != _discussToken) return;
        buffer.write(chunk);
        setState(() => _streamingText = buffer.toString());
      },
      onCompleted: (markdown) {
        if (!mounted || token != _discussToken) return;
        setState(() {
          _entries.add(ConversationEntry.agent(markdown));
          _discussing = false;
          _streamingText = '';
        });
      },
    );
  }

  void _stopDiscuss() {
    if (!_discussing) return;
    _discussToken++;
    _adapter.cancel();
    setState(() {
      if (_streamingText.isNotEmpty) {
        _entries.add(ConversationEntry.agent(_streamingText));
      }
      _discussing = false;
      _streamingText = '';
    });
  }

  /// Summarizes the current conversation into a BOD draft. The draft is kept
  /// in memory only; a Mission is NOT created automatically.
  Future<void> _generateBod() async {
    if (_bodGenerating || _discussing) return;
    final t = LocalizationService.instance.t;
    final model = _selectedModel;
    if (model == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t('select_model_first'))),
      );
      return;
    }
    if (_entries.isEmpty) return;
    final transcript = _entries
        .map((e) => '${e.fromUser ? 'Board' : 'AI'}: ${e.text}')
        .join('\n\n');
    final token = ++_discussToken;
    setState(() {
      _bodGenerating = true;
      _bodStream = '';
    });
    final buffer = StringBuffer();
    await _adapter.chat(
      model: model,
      conversation: [
        {
          'role': 'user',
          'content': 'The Board discussed the following topic:\n\n$transcript'
              '\n\nSummarize it into a Board of Directors (BOD) decision draft '
              'with a clear decision and action items.',
        },
      ],
      onStream: (chunk) {
        if (!mounted || token != _discussToken) return;
        buffer.write(chunk);
        setState(() => _bodStream = buffer.toString());
      },
      onCompleted: (draft) {
        if (!mounted || token != _discussToken) return;
        setState(() {
          _bodCounter++;
          _bodDraft = _BodDraft(
            id: 'BOD-${_bodCounter.toString().padLeft(5, '0')}',
            content: draft.trim().isEmpty ? _bodStream.trim() : draft.trim(),
          );
          _bodGenerating = false;
          _bodStream = '';
        });
      },
    );
  }

  void _approveBod() {
    if (_bodDraft == null) return;
    setState(() => _bodDraft = _bodDraft!.approvedCopy());
  }

  void _discardBod() {
    setState(() => _bodDraft = null);
  }

  /// Creates a Mission from the approved BOD. Uses only the BOD ID, the
  /// selected Department and the selected Priority; the description comes
  /// from the approved BOD. No new MissionService APIs.
  void _createMissionFromBod() {
    final bod = _bodDraft;
    if (bod == null || !bod.approved) return;
    final t = LocalizationService.instance.t;
    if (_missionDepartment == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t('select_department_for_mission'))),
      );
      return;
    }
    MissionService.instance.createMission(
      title: bod.id,
      description: bod.content,
      department: _missionDepartment!,
      priority: _missionPriority,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(t('mission_created'))),
    );
    setState(() => _bodDraft = null);
  }

  /// Creates a Mission directly from the Mission Assignment form (PR48):
  /// Title, Department, Description. Wires only the existing
  /// [MissionService.createMission]; the Department Inbox and the Board
  /// Queue update on their own because both listen to the same service.
  void _createMissionFromAssignment() {
    final t = LocalizationService.instance.t;
    final title = _assignTitleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t('enter_mission_title'))),
      );
      return;
    }
    final department = _assignDepartment;
    if (department == null || department.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t('select_department_for_mission'))),
      );
      return;
    }
    MissionService.instance.createMission(
      title: title,
      description: _assignDescriptionController.text.trim(),
      department: department,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(t('mission_created'))),
    );
    setState(() {
      _assignTitleController.clear();
      _assignDescriptionController.clear();
      _assignDepartment = null;
    });
  }

  String _statusLabel(MissionStatus status) =>
      LocalizationService.instance.t('status_${status.name}');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: Listenable.merge([
        MissionService.instance,
        RuntimeFolderService.instance,
      ]),
      builder: (context, _) {
        final t = LocalizationService.instance.t;
        final missions = MissionService.instance.missions;
        final latest = MissionService.instance.latestMission;

        return Container(
          color: theme.colorScheme.surface,
          child: Column(
            children: [
              _BoardHeader(theme: theme),
              const Divider(height: 1),
              // Primary UI: the Board Conversation expands to fill the space.
              Expanded(flex: 3, child: _conversationSection(theme)),
              const Divider(height: 1),
              // Secondary UI: collapsible panels. Scrollable so the Board
              // never overflows on short windows.
              Flexible(
                flex: 2,
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      _BoardCollapsibleSection(
                        title: t('board_decisions'),
                        expanded: _decisionsExpanded,
                        onToggle: () => setState(
                            () => _decisionsExpanded = !_decisionsExpanded),
                        child: _decisionsBody(theme, t),
                      ),
                      const Divider(height: 1),
                      _BoardCollapsibleSection(
                        title: t('mission_creation'),
                        expanded: _assignmentExpanded,
                        onToggle: () => setState(
                            () => _assignmentExpanded = !_assignmentExpanded),
                        child: _assignmentBody(theme, t),
                      ),
                      const Divider(height: 1),
                      _BoardCollapsibleSection(
                        title: t('mission_queue'),
                        expanded: _queueExpanded,
                        onToggle: () => setState(
                            () => _queueExpanded = !_queueExpanded),
                        child: _queueBody(theme, t, missions),
                      ),
                      const Divider(height: 1),
                      _BoardCollapsibleSection(
                        title: t('board_status'),
                        expanded: _statusExpanded,
                        onToggle: () => setState(
                            () => _statusExpanded = !_statusExpanded),
                        child: _statusBody(theme, t, latest),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Board Conversation: history + streaming reply + Discuss input.
  Widget _conversationSection(ThemeData theme) {
    final t = LocalizationService.instance.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12.0, 8.0, 12.0, 4.0),
          child: Row(
            children: [
              Icon(
                Icons.forum_outlined,
                size: 16,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  t('board_conversation'),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Tooltip(
                  message: t('conversation_model'),
                  child: Semantics(
                    label: t('conversation_model'),
                    container: true,
                    child: Row(
                      children: [
                        Text(
                          t('conversation_model'),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: DropdownButton<String>(
                            key: const Key('conversation_model_selector'),
                            value: _models.contains(_selectedModel)
                                ? _selectedModel
                                : null,
                            hint: Text(
                              _models.isEmpty
                                  ? t('no_local_models')
                                  : t('model'),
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
                                : (value) => setState(
                                    () => _selectedModel = value),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(child: _conversationList(theme)),
        _inputArea(theme),
      ],
    );
  }

  Widget _conversationList(ThemeData theme) {
    final t = LocalizationService.instance.t;
    final children = <Widget>[
      if (_entries.isEmpty && !_discussing)
        Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Text(
              t('start_board_conversation'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      if (_discussing)
        ConversationBubble(fromUser: false, text: _streamingText),
      for (final entry in _entries.reversed)
        ConversationBubble(fromUser: entry.fromUser, text: entry.text),
    ];

    return ListView(
      reverse: true,
      padding: const EdgeInsets.all(12.0),
      children: children,
    );
  }

  /// Discuss input: replace Execute with Discuss. No Execute, no Save.
  Widget _inputArea(ThemeData theme) {
    final t = LocalizationService.instance.t;
    return Container(
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _inputController,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: t('discuss_hint'),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              onSubmitted: (_) => _discuss(),
              textAlignVertical: TextAlignVertical.top,
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: _discussing ? null : _discuss,
            icon: const Icon(Icons.chat_bubble_outline, size: 18),
            label: Text(t('discuss')),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: _discussing ? _stopDiscuss : null,
            icon: const Icon(Icons.stop),
            label: Text(t('stop')),
          ),
        ],
      ),
    );
  }

  /// Board Decisions: Generate BOD → Draft BOD (Approve / Discard) →
  /// Create Mission (only after approval).
  Widget _decisionsBody(ThemeData theme, String Function(String) t) {
    final bod = _bodDraft;
    final Widget body;
    if (_bodGenerating) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            t('generating_bod'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (_bodStream.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6.0),
              child: SelectableText(_bodStream, style: theme.textTheme.bodySmall),
            ),
        ],
      );
    } else if (bod == null) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            t('no_discussion_yet'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: (_entries.isEmpty || _discussing) ? null : _generateBod,
            icon: const Icon(Icons.gavel_outlined, size: 18),
            label: Text(t('generate_bod')),
          ),
        ],
      );
    } else if (!bod.approved) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _InfoRow(label: t('bod_id'), value: bod.id),
          const SizedBox(height: 2),
          Text(
            t('draft_bod'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 120),
            child: SingleChildScrollView(
              child: SelectableText(bod.content, style: theme.textTheme.bodySmall),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              FilledButton.icon(
                onPressed: _approveBod,
                icon: const Icon(Icons.check, size: 18),
                label: Text(t('approve')),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _discardBod,
                icon: const Icon(Icons.close, size: 18),
                label: Text(t('discard')),
              ),
            ],
          ),
        ],
      );
    } else {
      final departments = RuntimeFolderService.instance.departments;
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _InfoRow(label: t('bod_id'), value: bod.id),
          const SizedBox(height: 2),
          Text(
            t('draft_bod'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 120),
            child: SingleChildScrollView(
              child: SelectableText(bod.content, style: theme.textTheme.bodySmall),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            t('approved_bod_note'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          _LabeledDropdown(
            label: t('department'),
            value: departments.contains(_missionDepartment)
                ? _missionDepartment
                : null,
            hint: t('select'),
            items: departments
                .map((d) => DropdownMenuItem(
                      value: d,
                      child: Text(d, overflow: TextOverflow.ellipsis),
                    ))
                .toList(),
            onChanged: (value) => setState(() => _missionDepartment = value),
          ),
          const SizedBox(height: 8),
          _LabeledDropdown(
            label: t('priority'),
            value: _missionPriority,
            hint: t('select'),
            items: _priorities
                .map((p) => DropdownMenuItem(
                      value: p,
                      child: Text(t('priority_$p')),
                    ))
                .toList(),
            onChanged: (value) =>
                setState(() => _missionPriority = value ?? 'normal'),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _createMissionFromBod,
            icon: const Icon(Icons.add_task_outlined, size: 18),
            label: Text(t('create_mission')),
          ),
        ],
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 260),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12.0, 4.0, 12.0, 8.0),
        child: body,
      ),
    );
  }

  /// Mission Assignment (PR48): a formal dispatch form. Title, Department and
  /// Description; creating a Mission wires only [MissionService.createMission].
  /// The Mission joins the Board Queue and the Department Inbox immediately
  /// because both listen to the same service.
  Widget _assignmentBody(ThemeData theme, String Function(String) t) {
    final departments = RuntimeFolderService.instance.departments;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 260),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12.0, 4.0, 12.0, 8.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('board_assign_title'),
              controller: _assignTitleController,
              maxLength: 80,
              decoration: InputDecoration(
                labelText: t('mission_title'),
                hintText: t('enter_mission_title'),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            _LabeledDropdown(
              key: const Key('board_assign_department'),
              label: t('department'),
              value: departments.contains(_assignDepartment)
                  ? _assignDepartment
                  : null,
              hint: t('select'),
              items: departments
                  .map((d) => DropdownMenuItem(
                        value: d,
                        child: Text(d, overflow: TextOverflow.ellipsis),
                      ))
                  .toList(),
              onChanged: (value) => setState(() => _assignDepartment = value),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('board_assign_description'),
              controller: _assignDescriptionController,
              maxLines: 3,
              maxLength: 400,
              decoration: InputDecoration(
                labelText: t('mission_description'),
                border: const OutlineInputBorder(),
                isDense: true,
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _createMissionFromAssignment,
              icon: const Icon(Icons.send_outlined, size: 18),
              label: Text(t('create_mission')),
            ),
          ],
        ),
      ),
    );
  }

  /// Mission Queue: existing missions grouped by status. Selecting one shows
  /// its Mission ID, Department, Status and Report Path. No Reassign, no
  /// Cancel, no placeholders.
  Widget _queueBody(
    ThemeData theme,
    String Function(String) t,
    List<Mission> missions,
  ) {
    const groups = [
      MissionStatus.assigned,
      MissionStatus.running,
      MissionStatus.review,
      MissionStatus.completed,
    ];
    Mission? selected;
    for (final mission in missions) {
      if (mission.id == _selectedQueueMissionId) {
        selected = mission;
        break;
      }
    }
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final status in groups) ...[
          Text(
            _statusLabel(status),
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          if (missions.where((m) => m.status == status).isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2.0),
              child: Text(
                '—',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            for (final mission in missions.reversed)
              if (mission.status == status)
                _QueueMissionTile(
                  mission: mission,
                  selected: mission.id == _selectedQueueMissionId,
                  onTap: () => setState(
                    () => _selectedQueueMissionId = mission.id,
                  ),
                ),
          const SizedBox(height: 6),
        ],
        if (selected != null) _queueDetail(theme, t, selected),
      ],
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 260),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12.0, 4.0, 12.0, 8.0),
        child: body,
      ),
    );
  }

  /// Detail of the selected Mission: Mission ID, Department, Status, Report
  /// Path, and a Mark Completed action for Review missions.
  Widget _queueDetail(
    ThemeData theme,
    String Function(String) t,
    Mission mission,
  ) {
    // PR53: navigate to the Department Workspace the same way the sidebar
    // headers do — select the department, then open its conversation tab.
    final hasDepartment = mission.department.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Divider(height: 16),
        _InfoRow(label: t('mission'), value: mission.id),
        _InfoRow(label: t('department'), value: mission.department),
        _InfoRow(label: t('status'), value: _statusLabel(mission.status)),
        if (mission.reportPath.isNotEmpty)
          _InfoRow(label: t('report_path'), value: mission.reportPath),
        if (hasDepartment)
          Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: OutlinedButton.icon(
              onPressed: () {
                RuntimeFolderService.instance
                    .selectDepartment(mission.department);
                widget.onOpenDepartment(mission.department);
              },
              icon: const Icon(Icons.open_in_new, size: 18),
              label: Text('Open ${mission.department} Workspace'),
            ),
          ),
        if (mission.status == MissionStatus.review)
          Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: FilledButton.icon(
              onPressed: () => MissionService.instance.completeMission(mission.id),
              icon: const Icon(Icons.check, size: 18),
              label: Text(t('mark_completed')),
            ),
          ),
      ],
    );
  }

  /// Board Status: the Board governs; it never executes.
  Widget _statusBody(ThemeData theme, String Function(String) t, Mission? latest) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12.0, 4.0, 12.0, 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _InfoRow(label: t('current_workspace'), value: t('board_mode')),
          _InfoRow(label: t('current_department'), value: '—'),
          _InfoRow(label: t('current_mission'), value: latest?.id ?? '—'),
        ],
      ),
    );
  }
}

/// A BOD (Board of Directors) decision draft, kept in memory only.
class _BodDraft {
  final String id;
  final String content;
  final bool approved;

  const _BodDraft({
    required this.id,
    required this.content,
    this.approved = false,
  });

  _BodDraft approvedCopy() =>
      _BodDraft(id: id, content: content, approved: true);
}

/// Board header row.
class _BoardHeader extends StatelessWidget {
  final ThemeData theme;

  const _BoardHeader({required this.theme});

  @override
  Widget build(BuildContext context) {
    final t = LocalizationService.instance.t;
    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: Row(
        children: [
          Icon(
            Icons.account_balance_outlined,
            size: 16,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              t('board_workspace'),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Collapsible section (Board Decisions / Mission Queue / Board Status).
class _BoardCollapsibleSection extends StatelessWidget {
  final String title;
  final bool expanded;
  final VoidCallback onToggle;
  final Widget child;

  const _BoardCollapsibleSection({
    required this.title,
    required this.expanded,
    required this.onToggle,
    required this.child,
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

/// A single Mission row in the Mission Queue.
class _QueueMissionTile extends StatelessWidget {
  final Mission mission;
  final bool selected;
  final VoidCallback onTap;

  const _QueueMissionTile({
    required this.mission,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: ListTile(
        dense: true,
        selected: selected,
        selectedTileColor: theme.colorScheme.primaryContainer
            .withValues(alpha: 0.4),
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 0),
        leading: const SizedBox(width: 8),
        title: Text(
          '${mission.id} · ${mission.title}',
          style: theme.textTheme.bodySmall,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          mission.department,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

/// Labeled dropdown used in the Create Mission form.
class _LabeledDropdown extends StatelessWidget {
  final String label;
  final String? value;
  final String hint;
  final List<DropdownMenuItem<String>> items;
  final ValueChanged<String?> onChanged;

  const _LabeledDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.hint,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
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
          child: DropdownButton<String>(
            value: value,
            hint: Text(hint, overflow: TextOverflow.ellipsis),
            isExpanded: true,
            isDense: true,
            items: items,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}

/// A label/value row.
class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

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
