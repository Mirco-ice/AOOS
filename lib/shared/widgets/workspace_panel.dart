import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../localization/localization_service.dart';
import '../models/mission.dart';
import '../services/markdown_preview_service.dart';
import '../services/mission_service.dart';
import '../services/mock_agent_adapter.dart';
import '../services/ollama_adapter.dart';
import '../services/runtime_folder_service.dart';
import '../services/runtime_loader.dart';
import '../services/runtime_writer.dart';
import 'markdown_view.dart';

/// CENTER panel: Conversation Workspace (primary).
/// The chairman communicates with the Agent here, like a chat interface.
///
/// PR38-001 vertical slice: the flow Department -> input -> Execute ->
/// "Working..." -> Markdown report -> Done is demoed through the
/// [MockAgentAdapter]. Nothing is sent to Ollama and nothing is written to
/// Runtime.
///
/// PR39: when [department] is provided the panel is pinned to that
/// department (a Conversation tab); otherwise it follows the global
/// RuntimeFolderService selection.
class WorkspacePanel extends StatefulWidget {
  const WorkspacePanel({super.key, this.department});

  /// Pins this panel to a specific Department, ignoring global selection
  /// changes. Null means "follow the global selection".
  final String? department;

  @override
  State<WorkspacePanel> createState() => _WorkspacePanelState();
}

class _WorkspacePanelState extends State<WorkspacePanel> {
  final TextEditingController _inputController = TextEditingController();
  final List<_ConversationEntry> _entries = [];
  final MockAgentAdapter _mockAgent = MockAgentAdapter();
  final OllamaAdapter _ollamaAdapter = OllamaAdapter();
  final RuntimeLoader _runtimeLoader = RuntimeLoader();

  /// Local models from the Ollama server, or a fallback entry when the server
  /// is unreachable so the demo flow still works without Ollama.
  List<String> _models = [];
  String? _selectedModel;

  String? _selectedDepartment;
  bool _awaitingAgent = false;
  bool _done = false;
  String _streamingText = '';

  /// Increments on every run so a stale completion from a stopped run cannot
  /// clobber a newer execution.
  int _runToken = 0;

  /// Relative path of the last report written back to Runtime, if any.
  String _savedReportPath = '';

  /// Whether the last execution used the real Ollama server.
  bool _usedRealAgent = false;

  // Markdown Preview collapsed by default. Opening a Markdown re-expands it.
  bool _previewExpanded = false;

  @override
  void initState() {
    super.initState();
    // A pinned Conversation tab keeps its department; otherwise follow the
    // global selection from the Conversation List.
    _selectedDepartment =
        widget.department ?? RuntimeFolderService.instance.selectedDepartment;
    RuntimeFolderService.instance.addListener(_onRuntimeFolderChanged);
    MarkdownPreviewService.instance.addListener(_onPreviewChanged);
    _loadModels();
  }

  /// Fetches the local Ollama models. When the server is unreachable the list
  /// stays empty and Execute falls back to the demo Mock Agent.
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

  /// Keeps the local department mirror in sync with the global selection.
  /// A pinned Conversation tab ignores global changes.
  void _onRuntimeFolderChanged() {
    if (!mounted) return;
    if (widget.department != null) return;
    setState(() {
      _selectedDepartment = RuntimeFolderService.instance.selectedDepartment;
    });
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

  @override
  void dispose() {
    RuntimeFolderService.instance.removeListener(_onRuntimeFolderChanged);
    MarkdownPreviewService.instance.removeListener(_onPreviewChanged);
    _inputController.dispose();
    super.dispose();
  }

  /// Runs the demo Agent locally: streams "Working..." progress lines, then
  /// freezes the generated Markdown report into the conversation history and
  /// marks the run as Done.
  Future<void> _runMock({
    required String department,
    required String task,
  }) async {
    final run = ++_runToken;
    await _mockAgent.execute(
      department: department,
      task: task,
      model: '(mock)',
      conversation: const [],
      onStream: (chunk) {
        if (!mounted || run != _runToken) return;
        setState(() => _streamingText = chunk);
      },
      onCompleted: (markdown) => _finishRun(department: department, markdown: markdown),
    );
  }

  /// Runs the task against the real local Ollama server. The Runtime context
  /// is booted from the selected Department so the Agent answers from the
  /// source of truth, then the Markdown report is streamed into the
  /// conversation.
  Future<void> _runReal({
    required String department,
    required String task,
  }) async {
    final run = ++_runToken;
    final model = _selectedModel!;

    // BOOT: load the Department context from the Runtime before asking.
    final session = await _runtimeLoader.load(department: department);
    if (!mounted || run != _runToken) return;

    final messages = <Map<String, String>>[];
    if (session.contextText.trim().isNotEmpty) {
      messages.insert(0, {
        'role': 'system',
        'content': 'Current Runtime\n'
            '-------------------\n'
            '${session.contextText.trim()}\n'
            '-------------------',
      });
    }
    messages.add({'role': 'user', 'content': task.isEmpty ? '(empty task)' : task});

    await _ollamaAdapter.execute(
      department: department,
      task: task,
      model: model,
      conversation: messages,
      onStream: (chunk) {
        if (!mounted || run != _runToken) return;
        setState(() => _streamingText += chunk);
      },
      onCompleted: (markdown) => _finishRun(department: department, markdown: markdown),
    );
  }

  /// Freezes a completed run into the conversation history and, when a
  /// Runtime is open, auto-saves the report back to Runtime through the
  /// [RuntimeWriter]. Saving is automatic: the chairman never has to press
  /// Save to persist a completed report.
  void _finishRun({
    required String department,
    required String markdown,
  }) {
    if (!mounted) return;
    setState(() {
      _entries.add(_ConversationEntry.agent(markdown));
      _awaitingAgent = false;
      _done = true;
      _streamingText = '';
    });
    // Auto-save to Runtime (best effort; the report already lives in the
    // conversation history even when no Runtime is selected).
    _autoSave(department: department, markdown: markdown);
  }

  /// Persists [markdown] to the Runtime as a timestamped report via
  /// [RuntimeWriter]. A successful save updates [RuntimeFolderService] and
  /// [MarkdownPreviewService] so the Explorer and the preview reflect it.
  Future<void> _autoSave({
    required String department,
    required String markdown,
  }) async {
    final savedPath = await RuntimeWriter().write(
      department: department,
      markdown: markdown,
    );
    if (!mounted) return;
    setState(() => _savedReportPath = savedPath ?? '');
  }

  void _handleExecute() {
    if (_awaitingAgent) return;
    // Department lock: no execution without a Department.
    final department = _selectedDepartment;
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

    setState(() {
      _entries.add(_ConversationEntry.user(
        task.isEmpty
            ? LocalizationService.instance.t('empty_task')
            : task,
      ));
      _awaitingAgent = true;
      _done = false;
      _streamingText = '';
      _savedReportPath = '';
      _usedRealAgent = _selectedModel != null;
    });
    _inputController.clear();

    if (_selectedModel != null) {
      _runReal(department: department, task: task);
    } else {
      _runMock(department: department, task: task);
    }
  }

  /// Stops the running Agent. Any pending completion is discarded.
  void _handleStop() {
    if (!_awaitingAgent) return;
    _runToken++; // Discard the pending completion.
    _ollamaAdapter.cancel();
    setState(() {
      _awaitingAgent = false;
      _streamingText = '';
    });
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
          // Department selector
          ListenableBuilder(
            listenable: RuntimeFolderService.instance,
            builder: (context, _) => _buildSelectorBar(
              theme,
              RuntimeFolderService.instance.departments,
            ),
          ),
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

  /// Top bar with Department selector. A pinned Conversation tab shows a
  /// static department label instead of a changeable dropdown.
  Widget _buildSelectorBar(ThemeData theme, List<String> departments) {
    final t = LocalizationService.instance.t;
    final pinned = widget.department;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
      child: Row(
        children: [
          Icon(Icons.apartment_outlined, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Text(t('department'), style: theme.textTheme.bodyMedium),
          const SizedBox(width: 8),
          Expanded(
            child: pinned != null
                ? Text(
                    pinned,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  )
                : DropdownButton<String>(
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
          const SizedBox(width: 12),
          Icon(Icons.smart_toy_outlined, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Text(t('model'), style: theme.textTheme.bodyMedium),
          const SizedBox(width: 8),
          SizedBox(
            width: 160,
            child: DropdownButton<String>(
              value: _models.contains(_selectedModel) ? _selectedModel : null,
              hint: Text(
                _models.isEmpty ? t('no_local_models') : t('model'),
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
          _selectedDepartment ?? folderService.selectedDepartment ?? '',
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
        _MessageBubble(fromUser: false, text: _streamingText),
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
          Focus(
            autofocus: false,
            onKeyEvent: (node, event) {
              // Ctrl+Enter dispatches the task immediately. Plain Enter keeps
              // its default newline behaviour in the multi-line field.
              if (event is KeyDownEvent &&
                  event.logicalKey == LogicalKeyboardKey.enter &&
                  HardwareKeyboard.instance.isControlPressed) {
                _handleExecute();
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: TextField(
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
          ),
          const SizedBox(height: 8),
          if (_done)
            Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: Row(
                children: [
                  Icon(
                    Icons.check_circle_outline,
                    size: 16,
                    color: theme.colorScheme.tertiary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _usedRealAgent && _selectedModel != null
                          ? '${t('done')} · $_selectedModel'
                          : t('done'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.tertiary,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _awaitingAgent ? null : _handleExecute,
                  icon: const Icon(Icons.play_arrow),
                  label: Text(t('execute')),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _awaitingAgent ? _handleStop : null,
                  icon: const Icon(Icons.stop),
                  label: Text(t('stop')),
                ),
              ),
            ],
          ),
          if (_savedReportPath.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6.0),
              child: Row(
                children: [
                  Icon(
                    Icons.description_outlined,
                    size: 14,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _savedReportPath,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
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
        child: fromUser
            ? SelectableText(displayText, style: theme.textTheme.bodySmall)
            : MarkdownView(text: displayText),
      ),
    );
  }
}
