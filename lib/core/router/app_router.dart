import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/features/achievements/presentation/achievements_page.dart';
import 'package:gym_tracker/features/calendar/presentation/calendar_page.dart';
import 'package:gym_tracker/features/calendar/presentation/session_detail_page.dart';
import 'package:gym_tracker/features/exercises/presentation/exercise_detail_page.dart';
import 'package:gym_tracker/features/exercises/presentation/exercise_edit_page.dart';
import 'package:gym_tracker/features/exercises/presentation/exercises_page.dart';
import 'package:gym_tracker/features/onboarding/presentation/welcome_page.dart';
import 'package:gym_tracker/features/plans/presentation/plan_day_page.dart';
import 'package:gym_tracker/features/plans/presentation/plan_detail_page.dart';
import 'package:gym_tracker/features/plans/presentation/plan_templates_page.dart';
import 'package:gym_tracker/features/plans/presentation/plans_page.dart';
import 'package:gym_tracker/features/progress/presentation/progress_page.dart';
import 'package:gym_tracker/features/settings/presentation/settings_page.dart';
import 'package:gym_tracker/features/share/presentation/share_stats_page.dart';
import 'package:gym_tracker/features/share/presentation/share_training_page.dart';
import 'package:gym_tracker/features/today/presentation/today_page.dart';
import 'package:gym_tracker/features/workout/presentation/workout_page.dart';
import 'package:gym_tracker/widgets/app_shell.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_router.g.dart';

@Riverpod(keepAlive: true)
GoRouter appRouter(Ref ref) {
  final router = GoRouter(
    initialLocation: AppRoutes.today,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.today,
                builder: (context, state) => const TodayPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.exercises,
                builder: (context, state) => const ExercisesPage(),
                routes: [
                  // 'new' must come before ':id'.
                  GoRoute(
                    path: 'new',
                    builder: (context, state) => const ExerciseEditPage(),
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (context, state) =>
                        ExerciseDetailPage(exerciseId: _idParam(state)),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        builder: (context, state) =>
                            ExerciseEditPage(exerciseId: _idParam(state)),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.plans,
                builder: (context, state) => const PlansPage(),
                routes: [
                  // 'templates' must come before ':planId'.
                  GoRoute(
                    path: 'templates',
                    builder: (context, state) => const PlanTemplatesPage(),
                  ),
                  GoRoute(
                    path: ':planId',
                    builder: (context, state) =>
                        PlanDetailPage(planId: _intParam(state, 'planId')),
                    routes: [
                      GoRoute(
                        path: 'days/:dayId',
                        builder: (context, state) => PlanDayPage(
                          planId: _intParam(state, 'planId'),
                          dayId: _intParam(state, 'dayId'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.calendar,
                builder: (context, state) => const CalendarPage(),
                routes: [
                  GoRoute(
                    path: 'sessions/:sessionId',
                    builder: (context, state) => SessionDetailPage(
                      sessionId: _intParam(state, 'sessionId'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.progress,
                builder: (context, state) => const ProgressPage(),
                routes: [
                  GoRoute(
                    path: 'achievements',
                    builder: (context, state) => const AchievementsPage(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.workout,
        builder: (context, state) => const WorkoutPage(),
      ),
      GoRoute(
        path: AppRoutes.welcome,
        builder: (context, state) => const WelcomePage(),
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (context, state) => const SettingsPage(),
      ),
      GoRoute(
        path: AppRoutes.shareStats,
        builder: (context, state) => const ShareStatsPage(),
      ),
      GoRoute(
        path: '/share/sessions/:sessionId',
        builder: (context, state) =>
            ShareTrainingPage(sessionId: _intParam(state, 'sessionId')),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
}

/// Parses an int path parameter (-1 if invalid → page shows "not found").
int _intParam(GoRouterState state, String name) =>
    int.tryParse(state.pathParameters[name] ?? '') ?? -1;

int _idParam(GoRouterState state) => _intParam(state, 'id');
