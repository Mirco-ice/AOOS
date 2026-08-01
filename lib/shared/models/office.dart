import 'package:flutter/material.dart';

/// Represents a single Office within the AOOS Workbench organization.
/// Each Office owns its own Workspace state (prompt, output, etc.).
///
/// Offices are derived from Runtime department objects and are NOT hardcoded.
class Office {
  final String id;
  final String name;
  final IconData icon;

  const Office({
    required this.id,
    required this.name,
    required this.icon,
  });
}

/// Derive a consistent IconData from a department title string.
/// Uses a deterministic hash so the same name always returns the same icon.
IconData _iconForName(String name) {
  const icons = <IconData>[
    Icons.business_outlined,
    Icons.apartment_outlined,
    Icons.category_outlined,
    Icons.work_outline_rounded,
    Icons.diversity_3_outlined,
    Icons.groups_outlined,
    Icons.meeting_room_outlined,
    Icons.self_improvement_outlined,
  ];

  final hash = name.toLowerCase().hashCode;
  return icons[hash % icons.length];
}

/// Create an Office from a department identifier and name.
Office createOffice({required String id, required String name}) {
  return Office(
    id: id,
    name: name,
    icon: _iconForName(name),
  );
}
