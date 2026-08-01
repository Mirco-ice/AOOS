/// A parsed Runtime Object document: its metadata block and its body.
class MetadataDocument {
  final Map<String, String> metadata;
  final String body;

  const MetadataDocument({required this.metadata, required this.body});
}

/// The Runtime Object Metadata Standard.
///
/// Every Runtime Object (BOD, Mission, Report, Observation, Current,
/// Project, Decision, Task) begins with a metadata block:
///
/// ---
/// ObjectType: Mission
/// ID: M-00018
/// Title: Runtime Guard
/// Status: Review
/// Department: Architecture
/// Owner: AOOS
/// Priority: High
/// Created: 2026-08-01
/// Updated: 2026-08-01
/// Tags:
/// Runtime
/// Guard
/// Related:
/// BOD-008
/// PR-008
/// ---
///
/// Standard fields: ObjectType, ID, Title, Status, Department, Owner,
/// Priority, Created, Updated, Tags, Related. Multi-line fields keep their
/// lines below the key.
///
/// The parser is a simple `Key: value` reader. It never guesses: a missing
/// field is an empty string. No Markdown rendering, no YAML package.
class RuntimeMetadataService {
  static final RuntimeMetadataService instance = RuntimeMetadataService();

  /// Line pattern of a metadata key: `Key: value` or a bare `Key:`.
  static final RegExp _keyPattern = RegExp(r'^([A-Za-z0-9_]+):\s*(.*)$');

  /// Parses [content] into its metadata map and body.
  ///
  /// Returns an empty metadata map and the whole [content] as the body when
  /// the document does not start with a closed `---` block.
  MetadataDocument parse(String content) {
    final lines = content.split('\n');
    if (lines.isEmpty || lines.first.trim() != '---') {
      return MetadataDocument(metadata: <String, String>{}, body: content);
    }

    final metadata = <String, String>{};
    final buffer = <String>[];
    var currentKey = '';
    var i = 1;
    var closed = false;

    void flush() {
      if (currentKey.isNotEmpty) {
        metadata[currentKey] = buffer.join('\n');
        buffer.clear();
      }
    }

    while (i < lines.length) {
      final line = lines[i];
      if (line.trim() == '---') {
        closed = true;
        i++;
        break;
      }
      final match = _keyPattern.firstMatch(line);
      if (match != null) {
        flush();
        currentKey = match.group(1)!;
        final value = match.group(2)?.trim() ?? '';
        if (value.isNotEmpty) buffer.add(value);
      } else if (currentKey.isNotEmpty) {
        buffer.add(line);
      }
      i++;
    }
    flush();

    if (!closed) {
      return MetadataDocument(metadata: <String, String>{}, body: content);
    }
    return MetadataDocument(
      metadata: metadata,
      body: lines.skip(i).join('\n'),
    );
  }

  /// Serializes [metadata] and [body] into a document with a metadata block.
  ///
  /// Returns [body] unchanged when [metadata] is empty.
  String serialize(Map<String, String> metadata, String body) {
    if (metadata.isEmpty) return body;
    final sb = StringBuffer()..writeln('---');
    metadata.forEach((key, value) {
      final parts = value.split('\n');
      if (parts.length == 1 && parts.first.isEmpty) {
        sb.writeln('$key:');
      } else if (parts.length == 1) {
        sb.writeln('$key: ${parts.first}');
      } else {
        sb.writeln('$key:');
        for (final part in parts) {
          sb.writeln(part);
        }
      }
    });
    sb.writeln('---');
    if (body.trim().isNotEmpty) sb.write(body);
    return sb.toString();
  }

  /// Parses [content], merges [updates] into the metadata and reserializes.
  ///
  /// Fields not listed in [updates] and the body are preserved verbatim.
  String update(String content, Map<String, String> updates) {
    final doc = parse(content);
    updates.forEach((key, value) => doc.metadata[key] = value);
    return serialize(doc.metadata, doc.body);
  }

  /// Splits a multi-line metadata field value (e.g. `Related`) into trimmed
  /// non-empty lines.
  static List<String> splitList(String? value) {
    if (value == null || value.trim().isEmpty) return const [];
    return value
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
  }
}
