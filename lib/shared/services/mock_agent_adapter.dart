import 'dart:async';
import 'agent_adapter.dart';

/// Demo Agent used by the PR38-001 vertical slice.
///
/// Simulates a real execution so the full Workbench flow can be demoed
/// without Ollama: Department -> input -> Execute -> "Working..." -> Markdown
/// report -> Done. Every report is generated locally; nothing is written to
/// Runtime.
class MockAgentAdapter implements AgentAdapter {
  /// Streams short progress messages, then delivers a generated Markdown
  /// report. No network, no Runtime access, no persistence.
  @override
  Future<void> execute({
    required String department,
    required String task,
    required String model,
    required List<Map<String, String>> conversation,
    required void Function(String message) onStream,
    required void Function(String markdown) onCompleted,
  }) async {
    const steps = ['Working', 'Working.', 'Working..', 'Analyzing task', 'Drafting report'];
    for (final step in steps) {
      onStream(step);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
    onCompleted(_buildReport(department: department, task: task));
  }

  /// A deterministic sample Markdown report describing the dispatched task.
  String _buildReport({
    required String department,
    required String task,
  }) {
    final title = task.trim().isEmpty ? 'Dispatched task' : task.trim();
    return [
      '---',
      'ObjectType: Report',
      'ID: PR-20260801-000000',
      'Department: $department',
      '---',
      '',
      '# Report',
      '',
      '## Task',
      '',
      title,
      '',
      '## Summary',
      '',
      'This is a demo report produced by the AOOS Mock Agent. The execution '
          'pipeline is working end to end: the Workbench dispatched a task to '
          'the "$department" department and received this Markdown report.',
      '',
      '## Findings',
      '',
      '- The Department workspace is reachable.',
      '- The Agent produced a Markdown report.',
      '- The Workbench displays the result immediately.',
      '',
      '## Next Steps',
      '',
      '- Connect a real Agent to replace the mock.',
      '- Save the report back to Runtime.',
      '',
    ].join('\n');
  }
}
