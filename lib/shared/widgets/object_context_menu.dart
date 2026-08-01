import 'package:flutter/material.dart';
import '../localization/localization_service.dart';

/// Context menu for Runtime objects (read-only).
/// Since Runtime is read-only, only "Open" action is available.
class ObjectContextMenu {
  static void show({
    required BuildContext context,
    required String entryName,
    required Offset position,
    ValueChanged<String>? onAction,
  }) {
    final t = LocalizationService.instance.t;
    final menuItems = <PopupMenuEntry<String>>[
      _buildMenuItem(Icons.open_in_new, t('open'), () => onAction?.call('open')),
      const PopupMenuDivider(),
      _buildMenuItem(Icons.info_outline, t('properties'),
          () => onAction?.call('properties')),
    ];

    showMenu(
      context: context,
      position: RelativeRect.fromRect(
        position & const Size(180, 200),
        Offset.zero &
            Size(
              MediaQuery.of(context).size.width,
              MediaQuery.of(context).size.height,
            ),
      ),
      items: menuItems,
      elevation: 8,
    );
  }

  static PopupMenuItem<String> _buildMenuItem(
    IconData icon,
    String label,
    VoidCallback onTap, {
    bool isDestructive = false,
  }) {
    final color = isDestructive ? Colors.red : null;
    return PopupMenuItem<String>(
      value: label.toLowerCase(),
      child: GestureDetector(
        onTap: onTap,
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 12),
            Text(label, style: TextStyle(color: color)),
          ],
        ),
      ),
    );
  }
}