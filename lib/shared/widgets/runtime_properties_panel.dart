import 'package:flutter/material.dart';
import '../localization/localization_service.dart';
import '../services/markdown_preview_service.dart';
import '../services/runtime_folder_service.dart';
import '../services/runtime_metadata_service.dart';

/// Properties region of the right panel (SPEC-001 §12).
///
/// Purely presentational: shows the parsed Runtime Object metadata (ObjectType,
/// ID, Department, Status, … and any extra fields) of the document currently
/// highlighted in the Runtime Explorer. Nothing here is edited and nothing is
/// read as Agent context.
class RuntimePropertiesPanel extends StatelessWidget {
  const RuntimePropertiesPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = LocalizationService.instance.t;

    return ListenableBuilder(
      listenable: Listenable.merge([
        RuntimeFolderService.instance,
        MarkdownPreviewService.instance,
      ]),
      builder: (context, _) {
        final file = RuntimeFolderService.instance.selectedFile;
        final content = MarkdownPreviewService.instance.content;

        return Container(
          width: double.infinity,
          color: theme.colorScheme.surfaceContainerLow,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12.0, 6.0, 12.0, 4.0),
                child: Row(
                  children: [
                    Icon(
                      Icons.tune,
                      size: 14,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      t('properties'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              _buildBody(theme, t, file, content),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBody(
    ThemeData theme,
    String Function(String) t,
    dynamic file,
    String content,
  ) {
    if (file == null) {
      return _empty(theme, t('no_document_selected'));
    }
    if (content.trim().isEmpty) {
      return _empty(theme, t('loading'));
    }

    final doc = RuntimeMetadataService.instance.parse(content);
    final entries = doc.metadata.entries.toList();
    if (entries.isEmpty) {
      return _empty(theme, t('no_object_metadata'));
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 200),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12.0, 8.0, 12.0, 10.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final entry in entries) ...[
              _PropertyRow(label: entry.key, value: entry.value, theme: theme),
              const SizedBox(height: 4),
            ],
          ],
        ),
      ),
    );
  }

  Widget _empty(ThemeData theme, String message) {
    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: Text(
        message,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// A single metadata property row.
class _PropertyRow extends StatelessWidget {
  final String label;
  final String value;
  final ThemeData theme;

  const _PropertyRow({
    required this.label,
    required this.value,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 100,
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.bold,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value.isEmpty ? '—' : value,
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}
