// This is a basic Flutter widget test.

import 'package:flutter_test/flutter_test.dart';

import 'package:aoos_workbench/app.dart';

void main() {
  testWidgets('App launches successfully', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const AoosWorkbenchApp());

    // Pump the timer duration used by RuntimeService.load().
    await tester.pump(const Duration(milliseconds: 300));

    // Verify that the app title is displayed.
    expect(find.text('AOOS Workbench'), findsOneWidget);
  });
}
