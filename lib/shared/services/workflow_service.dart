import 'package:flutter/foundation.dart';
import 'ollama_adapter.dart';
import 'runtime_loader.dart';
import 'runtime_write_service.dart';

/// Execution bridge between the Workbench and the AgentAdapter.
///
/// The Workbench collects inputs and calls [execute]. Streamed tokens and the
/// final Markdown report are exposed for the Workspace to display.
/// The UI never knows how the Agent works.
class WorkflowService extends ChangeNotifier {
  static final WorkflowService instance = WorkflowService();

  final OllamaAdapter _adapter = OllamaAdapter();

  String _streamText = '';
  List<String> _streamLines = [];
  String _markdown = '';
  bool _running = false;

  /// Live execution status, exposed to the Workspace status panel.
  String _currentStage = 'Idle';
  String _currentRuntimeFile = '';
  String _currentDepartment = '';
  String _currentWorkspace = '';
  bool _bootCompleted = false;
  final List<String> _bootSteps = [];

  /// Every real document event observed during boot.
  final List<BootLogEntry> _bootLog = [];

  /// Relative path of the last report written back to Runtime.
  String _savedReportPath = '';

  /// True while the Agent's latest result has not been saved to Runtime.
  bool _hasUnsavedResult = false;

  /// Ongoing conversation (role/content) sent to the Agent.
  final List<Map<String, String>> _conversation = [];

  /// Increments on every start so stale completions from a cancelled run
  /// cannot clobber a newer execution.
  int _runToken = 0;

  List<String> get streamLines => List.unmodifiable(_streamLines);
  String get markdown => _markdown;
  bool get running => _running;
  bool get isRunning => _running;

  /// The current workflow stage (boot, execution or idle).
  String get currentStage => _currentStage;

  /// The Markdown file currently being loaded/used as Runtime context.
  String get currentRuntimeFile => _currentRuntimeFile;

  /// The department the current execution is working for.
  String get currentDepartment => _currentDepartment;

  /// The resolved Department workspace folder, e.g.
  /// 04_Workspace/Departments/Product.
  String get currentWorkspace => _currentWorkspace;

  /// Whether the selected Department was loaded during boot.
  bool get departmentLoaded => _currentWorkspace.isNotEmpty;

  /// Whether the Runtime boot has completed for the current execution.
  bool get bootCompleted => _bootCompleted;

  /// Every boot step reported by the RuntimeLoader, in order.
  List<String> get bootSteps => List.unmodifiable(_bootSteps);

  /// Every real document event observed during boot, in order.
  List<BootLogEntry> get bootLog => List.unmodifiable(_bootLog);

  /// Whether the Agent's latest result is still waiting to be saved.
  ///
  /// True from the moment a reply completes until [save] succeeds or a new
  /// [execute] starts (which overwrites the previous result).
  bool get hasUnsavedResult => _hasUnsavedResult;

  /// Relative path of the last report written back to Runtime
  /// (e.g. `Product/Reports/PR-20260801-171530.md`). Empty until saved.
  String get savedReportPath => _savedReportPath;

  /// Starts a new execution: resets stream state and marks the service as
  /// running.
  void startExecution() {
    if (_running) return;
    _runToken++;
    _running = true;
    _streamText = '';
    _streamLines = [];
    _markdown = '';
    _currentStage = 'Idle';
    _currentRuntimeFile = '';
    _currentDepartment = '';
    _currentWorkspace = '';
    _bootCompleted = false;
    _bootSteps.clear();
    _bootLog.clear();
    _savedReportPath = '';
    _hasUnsavedResult = false;
    notifyListeners();
  }

  /// Cancels the active Agent execution immediately.
  void stopExecution() {
    if (!_running) return;
    _adapter.cancel();
    _running = false;
    _currentStage = 'Cancelled';
    notifyListeners();
  }

  Future<void> execute({
    required String department,
    required String task,
    required String model,
  }) async {
    if (_running) return;
    // Department lock: never boot, send to Ollama or produce a report when
    // no Department is selected.
    if (department.isEmpty || department == '(not selected)') return;
    startExecution();
    final token = _runToken;
    _currentDepartment = department;
    notifyListeners();

    // BOOT: RuntimeLoader reports every real boot step.
    // START_HERE → Department README → Department Workspace Markdown.
    _currentStage = 'Booting Runtime';
    notifyListeners();
    final session = await RuntimeLoader().load(
      department: department,
      onStep: (step) {
        if (token != _runToken) return;
        _bootSteps.add(step);
        _currentStage = step;
        if (step.startsWith('Loading ') &&
            (step.contains('/') || step.endsWith('.md'))) {
          _currentRuntimeFile = step.substring('Loading '.length);
        }
        notifyListeners();
      },
      onLog: (entry) {
        if (token != _runToken) return;
        _bootLog.add(entry);
        if (entry.status == BootLogStatus.loaded) {
          _currentRuntimeFile = entry.document;
        }
        notifyListeners();
      },
    );
    if (token != _runToken) return;
    _currentWorkspace = session.workspace;
    if (session.hasDepartment) {
      _currentRuntimeFile = '${session.workspace}/README.md';
    } else if (session.rootPath.isNotEmpty) {
      _currentRuntimeFile =
          '${session.rootPath}/${RuntimeLoader.startFile}';
    }
    _bootCompleted = true;
    notifyListeners();

    // BUILD CONTEXT: assemble the system prompt + user task.
    _currentStage = 'Building Context';
    notifyListeners();

    _conversation.add({
      'role': 'user',
      'content': task.isEmpty ? '(empty task)' : task,
    });

    // Current Runtime: START_HERE + selected Department + Workspace notes,
    // loaded by the RuntimeLoader. Appended to the System Prompt when present.
    final contextContent = session.contextText;
    final messages = List.of(_conversation);
    if (contextContent.isNotEmpty) {
      messages.insert(0, {
        'role': 'system',
        'content': 'Current Runtime\n'
            '-------------------\n'
            '$contextContent\n'
            '-------------------',
      });
    }

    // SEND REQUEST.
    _currentStage = 'Sending Request';
    notifyListeners();
    _currentStage = 'Waiting First Token';
    notifyListeners();

    await _adapter.execute(
      department: department,
      task: task,
      model: model,
      conversation: messages,
      onStream: (chunk) {
        if (token != _runToken) return;
        if (_currentStage == 'Waiting First Token' ||
            _currentStage == 'Sending Request') {
          _currentStage = 'Streaming Response';
        }
        _streamText += chunk;
        _streamLines = [_streamText];
        notifyListeners();
      },
      onCompleted: (markdown) {
        if (token != _runToken) return;
        _currentStage = 'Generating Markdown';
        notifyListeners();
        _markdown = markdown;
        _conversation.add({'role': 'assistant', 'content': markdown});
        _running = false;
        _currentStage = 'Completed';
        // The result is not written to Runtime automatically. It stays in
        // the Workbench until the chairman presses Save.
        _hasUnsavedResult = true;
        notifyListeners();
      },
    );
  }

  /// Saves the latest Agent result back to Runtime via [RuntimeWriteService].
  ///
  /// Only ever called from the Save button; execution never writes to Runtime
  /// automatically. A successful save clears the unsaved state.
  Future<void> save() async {
    if (_running || !_hasUnsavedResult || _markdown.isEmpty) return;
    final token = _runToken;
    _currentStage = 'Saving to Runtime';
    notifyListeners();
    final savedPath = await RuntimeWriteService.instance.writeReport(
      department: _currentDepartment,
      markdown: _markdown,
    );
    if (token != _runToken) return;
    if (savedPath != null) {
      _savedReportPath = savedPath;
      _currentRuntimeFile = savedPath;
      _hasUnsavedResult = false;
      _currentStage = 'Saved to Runtime';
    } else {
      _currentStage = 'Save Failed';
    }
    notifyListeners();
  }
}
