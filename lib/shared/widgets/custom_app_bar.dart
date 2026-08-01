import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../localization/localization_service.dart';
import 'settings_dialog.dart';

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