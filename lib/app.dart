import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'runtime/runtime.dart';
import 'shared/layout/workspace_layout.dart';
import 'shared/localization/localization_service.dart';
import 'shared/services/office_service.dart';
import 'shared/services/workspace_session_service.dart';

class AoosWorkbenchApp extends StatelessWidget {
  const AoosWorkbenchApp({super.key});

  @override
  Widget build(BuildContext context) {
    // The whole tree rebuilds when the language changes, so every visible
    // string refreshes immediately without restarting the app.
    return ListenableBuilder(
      listenable: LocalizationService.instance,
      builder: (context, _) => MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) {
              final service = RuntimeService();
              service.load();
              return service;
            },
          ),
          ChangeNotifierProvider(create: (_) => OfficeService()),
          ChangeNotifierProvider(create: (_) => WorkspaceSessionService()),
        ],
        child: MaterialApp(
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.system,
          home: const WorkspaceLayout(),
        ),
      ),
    );
  }
}
