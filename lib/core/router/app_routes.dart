import 'package:material_ui/material_ui.dart';

/// Route paths. Use these constants instead of string literals.
abstract final class AppRoutes {
  static const String today = '/today';
  static const String exercises = '/exercises';
  static const String plans = '/plans';
  static const String calendar = '/calendar';
  static const String progress = '/progress';

  /// Active workout; full-screen, outside the navigation shell.
  static const String workout = '/workout';

  /// Settings incl. backup; full-screen, outside the navigation shell.
  static const String settings = '/settings';

  /// Welcome intro on the first start; full-screen, outside the shell.
  static const String welcome = '/welcome';

  /// All achievements (badges), opened from the progress overview.
  static const String achievements = '/progress/achievements';

  /// Ready-made plans to copy.
  static const String planTemplates = '/plans/templates';

  static String plan(int planId) => '/plans/$planId';
  static String planDay(int planId, int dayId) => '/plans/$planId/days/$dayId';

  /// A performed workout (read-only detail), opened from the calendar.
  static String session(int sessionId) => '/calendar/sessions/$sessionId';

  /// Share image of a finished workout; full-screen, outside the shell.
  static String shareSession(int sessionId) => '/share/sessions/$sessionId';

  /// Share image of the statistics overview; full-screen, outside the shell.
  static const String shareStats = '/share/stats';

  static const String exerciseNew = '/exercises/new';
  static String exerciseDetail(int id) => '/exercises/$id';
  static String exerciseEdit(int id) => '/exercises/$id/edit';
}

/// A top-level navigation destination (bottom bar / navigation rail).
class AppDestination {
  const AppDestination({
    required this.path,
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Order here == branch order in the router == order in the navigation bar.
const List<AppDestination> appDestinations = [
  AppDestination(
    path: AppRoutes.today,
    label: 'Heute',
    icon: Icons.today_outlined,
    selectedIcon: Icons.today,
  ),
  AppDestination(
    path: AppRoutes.exercises,
    label: 'Übungen',
    icon: Icons.fitness_center_outlined,
    selectedIcon: Icons.fitness_center,
  ),
  AppDestination(
    path: AppRoutes.plans,
    label: 'Pläne',
    icon: Icons.list_alt_outlined,
    selectedIcon: Icons.list_alt,
  ),
  AppDestination(
    path: AppRoutes.calendar,
    label: 'Kalender',
    icon: Icons.calendar_month_outlined,
    selectedIcon: Icons.calendar_month,
  ),
  AppDestination(
    path: AppRoutes.progress,
    label: 'Fortschritt',
    icon: Icons.show_chart_outlined,
    selectedIcon: Icons.show_chart,
  ),
];
