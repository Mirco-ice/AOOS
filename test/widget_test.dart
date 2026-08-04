// This is a basic Flutter widget test.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aoos_workbench/app.dart';

void main() {
  testWidgets('App launches successfully', (WidgetTester tester) async {
    // Desktop-size surface: AOOS is a desktop app and the Workbench panels
    // are laid out for a wide window, not the 800x600 phone test surface.
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // Build our app and trigger a frame.
    await tester.pumpWidget(const AoosWorkbenchApp());

    // Pump the timer duration used by RuntimeService.load().
    await tester.pump(const Duration(milliseconds: 300));

    // Verify that the app title is displayed.
    expect(find.text('AOOS'), findsOneWidget);
  });
}
