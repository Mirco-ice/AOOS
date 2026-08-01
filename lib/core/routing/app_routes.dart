class AppRoutes {
  AppRoutes._();

  static const String dashboard = '/dashboard';
  static const String runtime = '/runtime';
  static const String agents = '/agents';
  static const String knowledge = '/knowledge';
  static const String tasks = '/tasks';
  static const String settings = '/settings';

  static const List<String> allRoutes = [
    dashboard,
    runtime,
    agents,
    knowledge,
    tasks,
    settings,
  ];
}