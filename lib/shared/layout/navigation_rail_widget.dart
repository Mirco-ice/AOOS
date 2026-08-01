import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../models/navigation_item.dart';

class NavigationRailWidget extends StatefulWidget {
  final int initialIndex;
  final ValueChanged<int> onItemTapped;

  const NavigationRailWidget({
    super.key,
    this.initialIndex = 0,
    required this.onItemTapped,
  });

  @override
  State<NavigationRailWidget> createState() => _NavigationRailWidgetState();
}

class _NavigationRailWidgetState extends State<NavigationRailWidget> {
  late int _selectedIndex;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
  }

  void _handleItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
    widget.onItemTapped(index);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: AppConstants.navigationRailWidth,
      child: NavigationRail(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _handleItemTapped,
        labelType: NavigationRailLabelType.none,
        destinations: NavigationItems.items.map((item) {
          return NavigationRailDestination(
            icon: Icon(item.icon),
            label: Text(item.label),
          );
        }).toList(),
      ),
    );
  }
}