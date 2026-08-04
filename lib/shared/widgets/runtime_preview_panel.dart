import 'package:flutter/material.dart';
import '../localization/localization_service.dart';
import '../services/markdown_preview_service.dart';

/// RIGHT panel: Markdown Preview.
///
/// Read-only preview of the document currently selected in the Runtime
/// Explorer (or a report opened from a conversation attachment). Rendered as
/// plain, selectable Markdown text. This is the only place beside a Document
/// tab where a Markdown body is shown — never inside the conversation.
class RuntimePreviewPanel extends StatelessWidget {
  const RuntimePreviewPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = LocalizationService.instance.t;

    return ListenableBuilder(
      listenable: MarkdownPreviewService.instance,
      builder: (context, _) {
        final service = MarkdownPreviewService.instance;
        final file = service.selectedFile;

        final Widget body;
        if (file == null) {
          body = Padding(
            padding: const EdgeInsets.all(10.0),
            child: Text(
              t('no_document_selected'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          );
        } else if (service.isLoading) {
          body = Padding(
            padding: const EdgeInsets.all(10.0),
            child: Text(
              t('loading'),
              style: theme.textTheme.bodySmall,
            ),
          );
        } else {
          body = SingleChildScrollView(
            padding: const EdgeInsets.all(10.0),
            child: SelectableText(
              service.content.isEmpty
                  ? t('empty_document')
                  : service.content,
              style: theme.textTheme.bodySmall,
            ),
          );
        }

        return Container(
          width: double.infinity,
          color: theme.colorScheme.surface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: double.infinity,
                color: theme.colorScheme.surfaceContainerLow,
                child: Row(
                  children: [
                    const SizedBox(width: 12),
                    Icon(
                      Icons.visibility_outlined,
                      size: 14,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        t('markdown_preview'),
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (file != null)
                      IconButton(
                        onPressed: service.clear,
                        icon: const Icon(Icons.close, size: 16),
                        visualDensity: VisualDensity.compact,
                        tooltip: t('close_preview'),
                      ),
                  ],
                ),
              ),
              const Divider(height: 1),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 200),
                child: body,
              ),
            ],
          ),
        );
      },
    );
  }
}
