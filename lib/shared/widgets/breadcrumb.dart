import 'package:flutter/material.dart';

class Breadcrumb extends StatelessWidget {
  final List<BreadcrumbItem> items;
  final ValueChanged<BreadcrumbItem>? onTap;

  const Breadcrumb({
    super.key,
    required this.items,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
      child: Wrap(
        spacing: 4.0,
        runSpacing: 2.0,
        children: List.generate(items.length * 2 - 1, (i) {
          if (i.isEven) {
            final idx = i ~/ 2;
            return _BreadcrumbItemWidget(
              item: items[idx],
              isLast: idx == items.length - 1,
              onTap: onTap,
            );
          } else {
            return Icon(Icons.chevron_right, size: 16, color: Colors.grey.shade500);
          }
        }),
      ),
    );
  }
}

class BreadcrumbItem {
  final String label;
  final IconData? icon;

  const BreadcrumbItem({required this.label, this.icon});
}

class _BreadcrumbItemWidget extends StatelessWidget {
  final BreadcrumbItem item;
  final bool isLast;
  final ValueChanged<BreadcrumbItem>? onTap;

  const _BreadcrumbItemWidget({
    required this.item,
    required this.isLast,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = isLast
        ? theme.colorScheme.onSurface
        : theme.colorScheme.onSurfaceVariant;

    return InkWell(
      onTap: isLast ? null : () => onTap?.call(item),
      borderRadius: BorderRadius.circular(4.0),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (item.icon != null) ...[
              Icon(item.icon, size: 16, color: color),
              const SizedBox(width: 4),
            ],
            Text(
              item.label,
              style: theme.textTheme.bodySmall?.copyWith(
                    color: color,
                    fontWeight: isLast ? FontWeight.bold : FontWeight.normal,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}