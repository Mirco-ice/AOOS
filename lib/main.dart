import 'package:flutter/material.dart';
import 'app.dart';
import 'shared/localization/localization_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalizationService.instance.load();
  runApp(const AoosWorkbenchApp());
}
