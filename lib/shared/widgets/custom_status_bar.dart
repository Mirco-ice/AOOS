import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../localization/localization_service.dart';

class CustomStatusBar extends StatelessWidget {
  const CustomStatusBar({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = LocalizationService.instance.t;

    return Container(
      height: AppConstants.statusBarHeight,
      color: theme.colorScheme.primary,
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Text(
              t('ready'),
              style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onPrimary,
                  ),
            ),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Text(
              t('status_flutter'),
              style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onPrimary,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}