import 'package:flutter/material.dart';
import '../../shared/framework/page_controller.dart';
import '../../shared/localization/localization_service.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> with PageControllerMixin {
  @override
  void onRefresh() {}

  @override
  bool executeCommand(String commandId, {dynamic argument}) {
    switch (commandId) {
      case 'search':
        _onSearch();
        return true;
      case 'new':
        _onNew();
        return true;
      case 'delete':
        _onDelete();
        return true;
      case 'edit':
        _onEdit();
        return true;
      default:
        return false;
    }
  }

  void _onSearch() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            LocalizationService.instance.t('search_toggled'),
          ),
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  void _onNew() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            LocalizationService.instance.t('new_setting'),
          ),
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  void _onDelete() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            LocalizationService.instance.t('delete_selected_setting'),
          ),
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  void _onEdit() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            LocalizationService.instance.t('edit_selected_setting'),
          ),
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = LocalizationService.instance.t;
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.settings, size: 64),
            const SizedBox(height: 16),
            Text(
              t('settings'),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              t('configure_preferences'),
              style: const TextStyle(fontSize: 14, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}