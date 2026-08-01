/// Contract between the Workbench and any Agent execution engine.
///
/// The Workbench only calls [execute]. The Agent reports progress through
/// [onStream] and the final Markdown report through [onCompleted].
/// The UI never knows how the Agent works.
abstract class AgentAdapter {
  Future<void> execute({
    required String department,
    required String task,
    required String model,
    required List<Map<String, String>> conversation,
    required void Function(String message) onStream,
    required void Function(String markdown) onCompleted,
  });
}
