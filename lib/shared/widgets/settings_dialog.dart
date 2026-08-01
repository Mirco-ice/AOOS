import 'package:flutter/material.dart';
import '../localization/localization_service.dart';

/// Opens the global Settings dialog.
///
/// Sections: General (functional — Language selector), AI, Runtime and
/// Developer (labels only, "Coming Soon"). The dialog re-translates itself
/// immediately when the language changes; no restart is needed.
Future<void> showSettingsDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _SettingsDialog(),
  );
}

class _SettingsDialog extends StatelessWidget {
  const _SettingsDialog();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LocalizationService.instance,
      builder: (context, _) {
        final t = LocalizationService.instance.t;
        final theme = Theme.of(context);
        return AlertDialog(
          title: Text(t('settings')),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Section(
                    icon: Icons.language_outlined,
                    title: t('general'),
                    subtitle: t('general_section_desc'),
                    child: _LanguageSelector(theme: theme),
                  ),
                  const SizedBox(height: 12),
                  _Section(
                    icon: Icons.smart_toy_outlined,
                    title: t('ai'),
                    subtitle: t('ai_section_desc'),
                    child: _ComingSoon(theme: theme),
                  ),
                  const SizedBox(height: 12),
                  _Section(
                    icon: Icons.memory_outlined,
                    title: t('runtime'),
                    subtitle: t('runtime_section_desc'),
                    child: _ComingSoon(theme: theme),
                  ),
                  const SizedBox(height: 12),
                  _Section(
                    icon: Icons.code_outlined,
                    title: t('developer'),
                    subtitle: t('developer_section_desc'),
                    child: _ComingSoon(theme: theme),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(t('close')),
            ),
          ],
        );
      },
    );
  }
}

/// A labeled settings block with an optional custom body.
class _Section extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget child;

  const _Section({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 6),
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

/// Functional language selector bound to [LocalizationService].
class _LanguageSelector extends StatelessWidget {
  final ThemeData theme;

  const _LanguageSelector({required this.theme});

  @override
  Widget build(BuildContext context) {
    final service = LocalizationService.instance;
    return Row(
      children: [
        SizedBox(
          width: 90,
          child: Text(
            service.t('language'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: DropdownButton<String>(
            value: service.currentLanguage,
            isExpanded: true,
            isDense: true,
            items: LocalizationService.availableLanguages.map((code) {
              return DropdownMenuItem(
                value: code,
                child: Text(
                  LocalizationService.languageNames[code] ?? code,
                ),
              );
            }).toList(),
            onChanged: (code) {
              if (code != null) service.setLanguage(code);
            },
          ),
        ),
      ],
    );
  }
}

/// "Coming Soon" placeholder used by non-functional settings sections.
class _ComingSoon extends StatelessWidget {
  final ThemeData theme;

  const _ComingSoon({required this.theme});

  @override
  Widget build(BuildContext context) {
    final t = LocalizationService.instance.t;
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        '${t('coming_soon')} · ${t('not_implemented')}',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.outline,
          fontStyle: FontStyle.italic,
        ),
      ),
    );
  }
}
