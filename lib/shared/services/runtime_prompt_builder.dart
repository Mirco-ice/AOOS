import 'runtime_loader.dart';

/// Builds the Agent system prompt from the Department Runtime (PR55).
///
/// Before every Agent execution the Runtime is booted — START_HERE.md, the
/// Department README and the Department workspace — and the system prompt is
/// assembled from exactly those files. The Agent answers from the Department
/// Runtime, never from a generic template.
///
/// The prompt is the only prompt sent to the LLM: the execution adapters do
/// not prepend their own generic instructions on top of it.
class RuntimePromptBuilder {
  const RuntimePromptBuilder();

  /// Renders the system prompt for [session].
  ///
  /// Section order mirrors the Runtime boot order: identity → START_HERE →
  /// Department profile → Department workspace. Every section is included
  /// only when the Runtime actually provided it, so the prompt always reflects
  /// the loaded files and never a hard-coded template.
  String build(RuntimeSession session) {
    final identity = session.agentIdentity.trim().isEmpty
        ? 'AOOS Agent'
        : session.agentIdentity.trim();

    final sections = <String>[
      'You are the $identity.',
      'The Department Runtime below is the single source of truth. '
          'Follow the START_HERE working principles, the Department profile '
          'and the Department workspace exactly as written. When the Runtime '
          'differs from your own knowledge, the Runtime wins.',
      if (session.startContent.trim().isNotEmpty)
        'START_HERE\n----------\n${session.startContent.trim()}',
      if (session.departmentContent.trim().isNotEmpty)
        'Department Profile\n------------------\n${session.departmentContent.trim()}',
      if (session.workspaceContent.trim().isNotEmpty)
        'Department Workspace\n--------------------\n${session.workspaceContent.trim()}',
      'Produce the requested work as a Markdown report written in the '
          'working language required by the START_HERE language policy '
          'above (Traditional Chinese by default), and use the terminology '
          'and standards of this Department Runtime.',
    ];

    return sections.join('\n\n');
  }
}
