import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../localization/localization_service.dart';
import '../services/model_service.dart';
import 'settings_dialog.dart';

/// Top application bar.
///
/// D2: the model selector lives here, not inside the conversation. It is
/// rendered only when an AI provider is reachable (ModelService.hasProvider)
/// and lets the chairman pick the model used for the next execution.
class CustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  const CustomAppBar({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(AppConstants.appBarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Text(AppConstants.appName),
      centerTitle: true,
      actions: [
        ListenableBuilder(
          listenable: ModelService.instance,
          builder: (context, _) {
            final models = ModelService.instance;
            if (!models.hasProvider) return const SizedBox.shrink();
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Tooltip(
                  message: LocalizationService.instance.t('refresh'),
                  child: IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.refresh),
                    onPressed: () => ModelService.instance.refresh(),
                  ),
                ),
                Tooltip(
                  message: LocalizationService.instance.t('default_model'),
                  child: Semantics(
                    label: LocalizationService.instance.t('default_model'),
                    container: true,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          LocalizationService.instance.t('default_model'),
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(width: 6),
                        DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            key: const Key('global_model_selector'),
                            value: models.selectedModel,
                            isDense: true,
                            borderRadius: BorderRadius.circular(8),
                            hint: Text(
                              LocalizationService.instance.t('model'),
                              overflow: TextOverflow.ellipsis,
                            ),
                            items: models.models.map((m) {
                              return DropdownMenuItem(
                                value: m,
                                child: SizedBox(
                                  width: 160,
                                  child: Text(
                                    m,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              );
                            }).toList(),
                            onChanged: (value) =>
                                ModelService.instance.select(value),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        IconButton(
          icon: const Icon(Icons.settings),
          tooltip: LocalizationService.instance.t('settings'),
          onPressed: () => showSettingsDialog(context),
        ),
        const SizedBox(width: 8),
      ],
    );
  }
}
