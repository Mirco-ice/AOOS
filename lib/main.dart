import 'package:flutter/material.dart';
import 'app.dart';
import 'shared/localization/localization_service.dart';
import 'shared/services/native_runtime_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalizationService.instance.load();
  // PR56: bootstrap the Runtime before the UI is built. A brand-new user is
  // never asked to create or select a Runtime: the Native Runtime is created,
  // selected and repaired automatically when no other Runtime is chosen.
  await NativeRuntimeService.instance.bootstrap();
  runApp(const AoosWorkbenchApp());
}
