import 'dart:io';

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
  const WorkspacePanel({super.key, this.department, this.onOpenDocument});

  /// Pins this panel to a specific Department, ignoring global selection
  /// changes. Null means "follow the global selection".
  final String? department;

  /// Opens a saved report in a dedicated Document tab (double-click-like
  /// behaviour, driven by the report attachment's [Open] action).
  final ValueChanged<File>? onOpenDocument;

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

  /// Whether the last execution used the real Ollama server.
  bool _usedRealAgent = false;

  @override
  void initState() {
    super.initState();
    // A pinned Conversation tab keeps its department; otherwise follow the
    // global selection from the Conversation List.
    _selectedDepartment =
        widget.department ?? RuntimeFolderService.instance.selectedDepartment;
    RuntimeFolderService.instance.addListener(_onRuntimeFolderChanged);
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

  @override
  void dispose() {
    RuntimeFolderService.instance.removeListener(_onRuntimeFolderChanged);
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

  /// Freezes a completed run into the conversation history and saves the
  /// report back to Runtime through the [RuntimeWriter].
  ///
  /// The report file is resolved up front so the agent bubble can present the
  /// attachment card immediately; the background save writes to that exact
  /// file. Saving is automatic: the chairman never has to press Save.
  void _finishRun({
    required String department,
    required String markdown,
  }) {
    if (!mounted) return;
    final report = RuntimeWriter().prepareReportFile(department);
    setState(() {
      _entries.add(_ConversationEntry.agent(markdown, reportFile: report));
      _awaitingAgent = false;
      _done = true;
      _streamingText = '';
    });
    _autoSave(department: department, markdown: markdown, report: report);
  }

  /// Persists [markdown] to [report] (the file already attached to the
  /// conversation bubble). Best effort: when no Runtime is open there is no
  /// file and the report simply stays in the conversation history.
  Future<void> _autoSave({
    required String department,
    required String markdown,
    File? report,
  }) async {
    if (report == null) return;
    await RuntimeWriter().write(
      department: department,
      markdown: markdown,
      target: report,
    );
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


  /// Conversation history, newest at the bottom.
  ///
  /// Agent completions are chat bubbles: a streaming run shows progress text,
  /// and a completed run that was saved to Runtime becomes a report
  /// attachment card. The Markdown document itself is never rendered inside
  /// the conversation — it is previewed on the right or opened in a tab.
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
        _MessageBubble(
          fromUser: entry.fromUser,
          text: entry.text,
          reportFile: entry.reportFile,
          onPreview: entry.reportFile == null
              ? null
              : () => _previewReport(entry.reportFile!),
          onOpen: entry.reportFile == null
              ? null
              : () => _openReport(entry.reportFile!),
        ),
    ];

    return ListView(
      reverse: true,
      padding: const EdgeInsets.all(12.0),
      children: children,
    );
  }

  /// Opens [file] in the right-hand Markdown Preview panel.
  void _previewReport(File file) {
    MarkdownPreviewService.instance.open(file);
  }

  /// Opens [file] in a dedicated Document tab.
  void _openReport(File file) {
    widget.onOpenDocument?.call(file);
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
///
/// [reportFile] is set once a completed agent run has been auto-saved back to
/// Runtime; it turns the bubble into a report attachment card.
class _ConversationEntry {
  final bool fromUser;
  final String text;
  File? reportFile;

  _ConversationEntry.user(this.text) : fromUser = true;
  _ConversationEntry.agent(this.text, {this.reportFile}) : fromUser = false;
}

/// A chat-style message bubble.
///
/// User messages are plain selectable text. Agent messages are chat bubbles:
/// while streaming they show the progress text, and a completed run that was
/// saved to Runtime is presented as a report attachment card. The Markdown
/// document itself is never rendered here.
class _MessageBubble extends StatelessWidget {
  final bool fromUser;
  final String text;

  /// The saved report file, when this agent message is a completed run.
  final File? reportFile;
  final VoidCallback? onPreview;
  final VoidCallback? onOpen;

  const _MessageBubble({
    required this.fromUser,
    required this.text,
    this.reportFile,
    this.onPreview,
    this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = LocalizationService.instance.t;

    final Widget content;
    if (fromUser) {
      content = SelectableText(
        text.isEmpty ? t('empty_task') : text,
        style: theme.textTheme.bodySmall,
      );
    } else if (reportFile != null) {
      content = _ReportAttachment(
        file: reportFile!,
        onPreview: onPreview,
        onOpen: onOpen,
      );
    } else {
      content = SelectableText(
        text.isEmpty ? t('working') : text,
        style: theme.textTheme.bodySmall,
      );
    }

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
        child: content,
      ),
    );
  }
}

/// A report attachment card inside an agent chat bubble: the report filename
/// with [Preview] (right-hand panel) and [Open] (document tab) actions.
class _ReportAttachment extends StatelessWidget {
  final File file;
  final VoidCallback? onPreview;
  final VoidCallback? onOpen;

  const _ReportAttachment({
    required this.file,
    this.onPreview,
    this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = LocalizationService.instance.t;
    final name = file.path.split(RegExp(r'[/\\]')).last;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(
              Icons.description_outlined,
              size: 16,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                name,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            OutlinedButton.icon(
              onPressed: onPreview,
              icon: const Icon(Icons.visibility_outlined, size: 16),
              label: Text(t('preview')),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: onOpen,
              icon: const Icon(Icons.open_in_new, size: 16),
              label: Text(t('open')),
            ),
          ],
        ),
      ],
    );
  }
}
