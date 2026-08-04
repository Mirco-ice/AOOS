import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'agent_adapter.dart';

/// Executes tasks against a local Ollama server.
///
/// Every response token is streamed back through [onStream]; the complete
/// report is delivered through [onCompleted]. No mock responses.
class OllamaAdapter implements AgentAdapter {
  static const String _endpoint = 'http://127.0.0.1:11434/api/chat';
  static const String _tagsEndpoint = 'http://127.0.0.1:11434/api/tags';

  /// Reference to the active request, used by [cancel].
  HttpClientRequest? _activeRequest;
  bool _cancelled = false;

  /// Immediately closes the active HTTP connection and stops streaming.
  /// No more tokens are delivered after this call.
  void cancel() {
    _cancelled = true;
    _activeRequest?.abort();
    _activeRequest = null;
  }

  /// Fetches the list of local model names from the Ollama server.
  Future<List<String>> fetchModels() async {
    final client = HttpClient()..findProxy = (_) => 'DIRECT';
    try {
      final request = await client.getUrl(Uri.parse(_tagsEndpoint));
      request.headers.contentType = ContentType.json;
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode != 200) {
        debugPrint(
            '[OllamaAdapter] fetchModels status ${response.statusCode}');
        return const [];
      }
      final data = jsonDecode(body) as Map<String, dynamic>;
      final models = data['models'];
      if (models is! List) return const [];
      return models
          .whereType<Map<String, dynamic>>()
          .map((m) => m['name']?.toString() ?? '')
          .where((n) => n.isNotEmpty)
          .toList();
    } catch (e) {
      debugPrint('[OllamaAdapter] fetchModels error: $e');
      return const [];
    } finally {
      client.close();
    }
  }

  @override
  Future<void> execute({
    required String department,
    required String task,
    required String model,
    required List<Map<String, String>> conversation,
    required void Function(String message) onStream,
    required void Function(String markdown) onCompleted,
  }) {
    // PR55: the caller (Workbench) already boots the Department Runtime and
    // supplies the system prompt built from START_HERE + README + Department
    // profile. Never shadow it with a generic template.
    final hasSystem = conversation.any((m) => m['role'] == 'system');
    final messages = <Map<String, dynamic>>[
      if (!hasSystem)
        {
          'role': 'system',
          'content': 'You are the AOOS Agent working for department '
              '"$department". Answer the dispatched task and produce a '
              'concise Markdown report.',
        },
      ...conversation,
    ];
    return _sendMessages(
      model: model,
      messages: messages,
      onStream: onStream,
      onCompleted: onCompleted,
    );
  }

  /// Streams a free-form discussion with the model (Board Conversation and
  /// BOD generation). There is no department or report framing: the Board
  /// talks with the AI, it does not execute a mission.
  ///
  /// When [runtimeContext] is provided it is appended to the system prompt as
  /// the single source of truth for the discussion.
  Future<void> chat({
    required String model,
    required List<Map<String, String>> conversation,
    required void Function(String message) onStream,
    required void Function(String response) onCompleted,
    String? runtimeContext,
  }) {
    final system = StringBuffer()
      ..write('You are the AOOS Board Decision Assistant. Discuss topics '
          'with the Board, answer concisely, and help draft Board '
          'decisions.');
    if (runtimeContext != null && runtimeContext.trim().isNotEmpty) {
      system
        ..write('\n\nThe following Runtime Context is the single source of '
            'truth. Only use what exists in the Runtime; never guess or '
            'summarize from memory.')
        ..write('\n\n=== Runtime Context ===\n')
        ..write(runtimeContext.trim());
    }
    final messages = <Map<String, dynamic>>[
      {'role': 'system', 'content': system.toString()},
      ...conversation,
    ];
    return _sendMessages(
      model: model,
      messages: messages,
      onStream: onStream,
      onCompleted: onCompleted,
    );
  }

  /// Shared streaming core: posts [messages] to Ollama, streams every token
  /// through [onStream] and delivers the trimmed response through
  /// [onCompleted]. No mock responses.
  Future<void> _sendMessages({
    required String model,
    required List<Map<String, dynamic>> messages,
    required void Function(String message) onStream,
    required void Function(String response) onCompleted,
  }) async {
    final client = HttpClient()..findProxy = (_) => 'DIRECT';
    final buffer = StringBuffer();
    _cancelled = false;
    String? error;

    try {
      final request = await client.postUrl(Uri.parse(_endpoint));
      _activeRequest = request;
      request.headers.contentType = ContentType.json;
      request.write(
        jsonEncode({'model': model, 'stream': true, 'messages': messages}),
      );

      if (_cancelled) {
        request.abort();
      } else {
        final response = await request.close();

        await for (final line in response
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
          if (_cancelled) break;
          final trimmed = line.trim();
          if (trimmed.isEmpty) continue;
          try {
            final data = jsonDecode(trimmed) as Map<String, dynamic>;
            final message = data['message'];
            if (message is Map<String, dynamic>) {
              final content = message['content'];
              if (content is String && content.isNotEmpty) {
                buffer.write(content);
                onStream(content);
              }
            }
            if (data['done'] == true) break;
          } catch (e) {
            debugPrint('[OllamaAdapter] Parse error: $e');
          }
        }
      }
    } catch (e) {
      debugPrint('[OllamaAdapter] Error: $e');
      error = e.toString();
    } finally {
      _activeRequest = null;
      client.close(force: true);
    }

    if (_cancelled) {
      onCompleted('Execution cancelled.');
    } else if (error != null) {
      onStream('Error: $error');
      onCompleted(
        'Failed to reach Ollama at $_endpoint.\n\n'
        'Make sure the local Ollama server is running.\n\nError: $error',
      );
    } else {
      final response = buffer.toString().trim();
      onCompleted(response.isEmpty ? '(empty response)' : response);
    }
  }
}
