import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../localization/localization_service.dart';
import '../services/markdown_preview_service.dart';
import '../services/mock_agent_adapter.dart';
import '../services/model_service.dart';
import '../services/ollama_adapter.dart';
import '../services/runtime_folder_service.dart';
import '../services/runtime_loader.dart';
import '../services/runtime_prompt_builder.dart';
import '../services/runtime_write_service.dart';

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
  const WorkspacePanel({
    super.key,
    this.department,
    this.onOpenDocument,
    this.onReportSaved,
    this.inputFocusNode,
  });

  /// Pins this panel to a specific Department, ignoring global selection
  /// changes. Null means "follow the global selection".
  final String? department;

  /// Optional focus node for the composer. The Department Inbox uses this to
  /// bring focus back to the chat so a Running mission can be continued
  /// (PR47 "Continue").
  final FocusNode? inputFocusNode;

  /// Opens a saved report in a dedicated Document tab (double-click-like
  /// behaviour, driven by the report attachment's [Open] action).
  final ValueChanged<File>? onOpenDocument;

  /// Called with the report file once a completed run has been saved back to
  /// the Runtime. The Department Workspace uses this to enable "Submit Work
  /// Report" (PR45).
  final ValueChanged<File>? onReportSaved;

  @override
  State<WorkspacePanel> createState() => _WorkspacePanelState();
}

class _WorkspacePanelState extends State<WorkspacePanel> {
  final TextEditingController _inputController = TextEditingController();
  final List<_ConversationEntry> _entries = [];
  final MockAgentAdapter _mockAgent = MockAgentAdapter();
  final OllamaAdapter _ollamaAdapter = OllamaAdapter();
  final RuntimeLoader _runtimeLoader = RuntimeLoader();
  final RuntimePromptBuilder _promptBuilder = RuntimePromptBuilder();

  String? _selectedDepartment;
  bool _awaitingAgent = false;
  String _streamingText = '';

  /// Increments on every run so a stale completion from a stopped run cannot
  /// clobber a newer execution.
  int _runToken = 0;

  @override
  void initState() {
    super.initState();
    // A pinned Conversation tab keeps its department; otherwise follow the
    // global selection from the Conversation List.
    _selectedDepartment =
        widget.department ?? RuntimeFolderService.instance.selectedDepartment;
    RuntimeFolderService.instance.addListener(_onRuntimeFolderChanged);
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
    required String model,
  }) async {
    final run = ++_runToken;

    // BOOT: load the Department context from the Runtime before asking.
    final session = await _runtimeLoader.load(department: department);
    if (!mounted || run != _runToken) return;

    final messages = <Map<String, String>>[];
    final systemPrompt = _promptBuilder.build(session);
    if (systemPrompt.trim().isNotEmpty) {
      messages.insert(0, {'role': 'system', 'content': systemPrompt});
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
  /// report back to Runtime through the [RuntimeWriteService].
  ///
  /// The report file is resolved up front so the agent bubble can present the
  /// attachment card immediately; the background save writes to that exact
  /// file. Saving is automatic: the chairman never has to press Save.
  void _finishRun({
    required String department,
    required String markdown,
  }) {
    if (!mounted) return;
    final report = RuntimeWriteService.instance.prepareReportFile(department);
    final entry = _ConversationEntry.agent(markdown, reportFile: report);
    setState(() {
      _entries.add(entry);
      _entries.add(_ConversationEntry.followUp(
        LocalizationService.instance.t('waiting_for_next_instruction'),
      ));
      _awaitingAgent = false;
      _streamingText = '';
    });
    if (report != null) {
      _autoSave(department: department, markdown: markdown, entry: entry);
    }
  }

  /// Persists [markdown] to the file attached to [entry]. The card's Status
  /// reflects the outcome: Saved only after the Runtime write confirmed,
  /// Save Failed when it did not (never a false "Saved").
  Future<void> _autoSave({
    required String department,
    required String markdown,
    required _ConversationEntry entry,
  }) async {
    final result = await RuntimeWriteService.instance.writeReport(
      department: department,
      markdown: markdown,
      target: entry.reportFile,
    );
    if (result != null) {
      final saved = entry.reportFile;
      if (saved != null) widget.onReportSaved?.call(saved);
    }
    if (!mounted) return;
    setState(() {
      entry.reportStatus = result == null
          ? _ReportStatus.failed
          : _ReportStatus.saved;
    });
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
      _streamingText = '';
    });
    _inputController.clear();

    // The app bar holds the model selector (D2); a selected model means the
    // real Agent, otherwise the demo Mock Agent.
    final model = ModelService.instance.selectedModel;
    if (model != null) {
      _runReal(department: department, task: task, model: model);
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      color: theme.colorScheme.surface,
      child: Column(
        children: [
          // Middle: conversation history
          Expanded(child: _buildConversation(theme)),
          // Bottom: single-line composer with a single Execute/Stop button
          _buildInputArea(theme),
        ],
      ),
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
        _MessageBubble(
          fromUser: false,
          text: _streamingText,
          isStreaming: true,
        ),
      for (final entry in _entries.reversed)
        _MessageBubble(
          fromUser: entry.fromUser,
          text: entry.text,
          reportFile: entry.reportFile,
          reportStatus: entry.reportStatus,
          followUp: entry.isFollowUp,
          onPreview: entry.reportFile == null
              ? null
              : () => _previewReport(entry.reportFile!),
          onOpen: entry.reportFile == null
              ? null
              : () => _openReport(entry.reportFile!),
          onCopyPath: entry.reportFile == null
              ? null
              : () => _copyReportPath(entry.reportFile!),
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

  /// Copies the report's absolute path to the clipboard and confirms it.
  Future<void> _copyReportPath(File file) async {
    await Clipboard.setData(ClipboardData(text: file.path));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(LocalizationService.instance.t('path_copied')),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  /// Bottom composer: single-line prompt with a single Execute/Stop button.
  ///
  /// Enter dispatches the task. While a run is active the same button shows
  /// ■ Stop (never both); the composer keeps its single-row shape.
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
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Focus(
              autofocus: false,
              onKeyEvent: (node, event) {
                // Ctrl+Enter dispatches from the composer. Plain Enter in the
                // single-line field submits through onSubmitted.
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
                focusNode: widget.inputFocusNode,
                minLines: 1,
                maxLines: 1,
                onSubmitted: (_) => _handleExecute(),
                decoration: InputDecoration(
                  hintText: t('type_message_hint'),
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: _awaitingAgent ? _handleStop : _handleExecute,
            icon: Icon(_awaitingAgent ? Icons.stop : Icons.play_arrow),
            label: Text(_awaitingAgent ? t('stop') : t('execute')),
          ),
        ],
      ),
    );
  }
}

/// Save outcome of a report attached to a conversation entry.
enum _ReportStatus { pending, saved, failed }

/// A single message in the conversation history.
///
/// [reportFile] is set once a completed agent run has been auto-saved back to
/// Runtime; it turns the bubble into a report attachment card.
class _ConversationEntry {
  final bool fromUser;
  final String text;
  File? reportFile;

  /// A neutral assistant follow-up ("Waiting for your next instruction.")
  /// emitted after a completed run. Its text is shown as-is, unlike a
  /// completed run whose Markdown body is never rendered inline.
  final bool isFollowUp;

  /// Drives the report card Status line. Updated after the Runtime write
  /// confirms or fails.
  _ReportStatus reportStatus;

  _ConversationEntry.user(this.text)
      : fromUser = true,
        isFollowUp = false,
        reportStatus = _ReportStatus.pending;
  _ConversationEntry.agent(this.text, {this.reportFile})
      : fromUser = false,
        isFollowUp = false,
        reportStatus = _ReportStatus.pending;
  _ConversationEntry.followUp(this.text)
      : fromUser = false,
        isFollowUp = true,
        reportStatus = _ReportStatus.pending;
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
  final VoidCallback? onCopyPath;

  /// Save outcome for [reportFile]; only meaningful when the file is set.
  final _ReportStatus reportStatus;

  /// True for the live streaming bubble (a run in progress). A completed
  /// agent run without a saved report shows a neutral completion note
  /// instead of the raw Markdown body.
  final bool isStreaming;

  /// True for the neutral assistant follow-up emitted after a run.
  final bool followUp;

  const _MessageBubble({
    required this.fromUser,
    required this.text,
    this.reportFile,
    this.onPreview,
    this.onOpen,
    this.onCopyPath,
    this.reportStatus = _ReportStatus.pending,
    this.isStreaming = false,
    this.followUp = false,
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
        status: reportStatus,
        onPreview: onPreview,
        onOpen: onOpen,
        onCopyPath: onCopyPath,
      );
    } else if (isStreaming) {
      content = SelectableText(
        text.isEmpty ? t('working') : text,
        style: theme.textTheme.bodySmall,
      );
    } else if (followUp) {
      content = Text(
        text.isEmpty ? t('completed') : text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      );
    } else {
      content = Text(
        t('completed'),
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      );
    }

    return Align(
      alignment: fromUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: fromUser
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4.0),
            child: Text(
              fromUser ? t('user') : t('assistant'),
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Container(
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
        ],
      ),
    );
  }
}

/// A report attachment card inside an agent chat bubble: the report filename,
/// a live Save status, and exactly three actions — [Preview], [Open] and
/// [Copy Path] (wireframe section 3). Nothing more.
class _ReportAttachment extends StatelessWidget {
  final File file;
  final _ReportStatus status;
  final VoidCallback? onPreview;
  final VoidCallback? onOpen;
  final VoidCallback? onCopyPath;

  const _ReportAttachment({
    required this.file,
    required this.status,
    this.onPreview,
    this.onOpen,
    this.onCopyPath,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = LocalizationService.instance.t;
    final name = file.path.split(RegExp(r'[/\\]')).last;

    final (statusLabel, statusColor) = switch (status) {
      _ReportStatus.saved => (t('status_saved'), theme.colorScheme.tertiary),
      _ReportStatus.failed => (
          t('status_save_failed'),
          theme.colorScheme.error,
        ),
      _ReportStatus.pending => (t('status_saving'), theme.colorScheme.onSurfaceVariant),
    };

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
        const SizedBox(height: 6),
        Row(
          children: [
            Icon(
              status == _ReportStatus.failed
                  ? Icons.error_outline
                  : Icons.check_circle_outline,
              size: 14,
              color: statusColor,
            ),
            const SizedBox(width: 6),
            Text(
              '${t('status')}: $statusLabel',
              style: theme.textTheme.bodySmall?.copyWith(
                color: statusColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            OutlinedButton.icon(
              onPressed: onPreview,
              icon: const Icon(Icons.visibility_outlined, size: 16),
              label: Text(t('preview')),
            ),
            FilledButton.icon(
              onPressed: onOpen,
              icon: const Icon(Icons.open_in_new, size: 16),
              label: Text(t('open')),
            ),
            OutlinedButton.icon(
              onPressed: onCopyPath,
              icon: const Icon(Icons.copy, size: 16),
              label: Text(t('copy_path')),
            ),
          ],
        ),
      ],
    );
  }
}
