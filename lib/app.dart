import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker/core/platform/app_icon_switcher.dart';
import 'package:gym_tracker/core/router/app_router.dart';
import 'package:gym_tracker/core/theme/app_theme.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/settings/preferences.dart';
import 'package:gym_tracker/features/onboarding/presentation/onboarding_gate.dart';
import 'package:gym_tracker/features/reminders/presentation/reminder_sync.dart';
import 'package:gym_tracker/features/workout/presentation/rest_notification_sync.dart';
import 'package:material_ui/material_ui.dart';

class GymTrackerApp extends ConsumerWidget {
  const GymTrackerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Launcher icon follows the setting (also after a backup restore).
    // `apply` is a no-op when the icon is already active.
    ref.listen(preferencesProvider.select((p) => p.value?.appIcon), (_, icon) {
      if (icon != null) {
        unawaited(ref.read(appIconSwitcherProvider).apply(icon));
      }
    });
    final themeMode =
        ref.watch(preferencesProvider).value?.themeMode ?? AppThemeMode.system;
    return MaterialApp.router(
      title: 'Gym Tracker',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: switch (themeMode) {
        AppThemeMode.system => ThemeMode.system,
        AppThemeMode.light => ThemeMode.light,
        AppThemeMode.dark => ThemeMode.dark,
      },
      locale: const Locale('de', 'DE'),
      supportedLocales: const [Locale('de', 'DE')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: ref.watch(appRouterProvider),
      builder: (context, child) => OnboardingGate(
        child: ReminderSync(
          child: RestNotificationSync(child: child ?? const SizedBox.shrink()),
        ),
      ),
    );
  }
}
