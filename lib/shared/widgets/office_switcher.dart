import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../localization/localization_service.dart';
import '../services/office_service.dart';

/// Office Switcher bar that allows the user to switch between Offices.
///
/// Placed above the Workspace content. Switching an Office changes only
/// the Workspace; Runtime Explorer and Workbench Data remain unchanged.
class OfficeSwitcher extends StatelessWidget {
  const OfficeSwitcher({super.key});

  @override
  Widget build(BuildContext context) {
    final service = context.watch<OfficeService>();
    final theme = Theme.of(context);
    final selected = service.selectedOffice;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      color: theme.colorScheme.surfaceContainerHighest,
      child: Row(
        children: [
          // Label
          Icon(
            Icons.meeting_room_outlined,
            size: 16,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 4),
          Text(
            LocalizationService.instance.t('office_label'),
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 8),
          // Office chips
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final office in service.offices) ...[
                    FilterChip(
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            office.icon,
                            size: 16,
                            color: office.id == selected?.id
                                ? theme.colorScheme.onPrimary
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(office.name),
                        ],
                      ),
                      selected: office.id == selected?.id,
                      onSelected: (_) => service.selectOffice(office.id),
                      labelStyle: theme.textTheme.labelMedium?.copyWith(
                        color: office.id == selected?.id
                            ? theme.colorScheme.onPrimary
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}