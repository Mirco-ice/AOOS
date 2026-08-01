import 'package:flutter/material.dart';

class NavigationItem {
  final String label;
  final IconData icon;
  final String route;

  const NavigationItem({
    required this.label,
    required this.icon,
    required this.route,
  });
}

class NavigationItems {
  NavigationItems._();

  static const List<NavigationItem> items = [
    NavigationItem(
      label: 'Dashboard',
      icon: Icons.dashboard,
      route: '/dashboard',
    ),
    NavigationItem(
      label: 'Runtime',
      icon: Icons.play_circle_outline,
      route: '/runtime',
    ),
    NavigationItem(
      label: 'Board',
      icon: Icons.memory,
      route: '/board',
    ),
    NavigationItem(
      label: 'Department',
      icon: Icons.business,
      route: '/department',
    ),
    NavigationItem(
      label: 'Project',
      icon: Icons.folder_outlined,
      route: '/project',
    ),
    NavigationItem(
      label: 'Agent',
      icon: Icons.smart_toy,
      route: '/agent',
    ),
    NavigationItem(
      label: 'Task',
      icon: Icons.checklist,
      route: '/task',
    ),
    NavigationItem(
      label: 'Knowledge',
      icon: Icons.menu_book,
      route: '/knowledge',
    ),
    NavigationItem(
      label: 'Monitor',
      icon: Icons.monitor_outlined,
      route: '/monitor',
    ),
    NavigationItem(
      label: 'Settings',
      icon: Icons.settings,
      route: '/settings',
    ),
  ];
}