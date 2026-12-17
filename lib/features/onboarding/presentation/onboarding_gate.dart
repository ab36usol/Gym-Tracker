import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker/core/router/app_router.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/settings/preferences.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the welcome intro once, on the first start of a fresh install.
///
/// Checked once per app run, as soon as the preferences are loaded. Users
/// who already have plans or trainings (update from an older version,
/// restored backup) never see it: the flag is set silently instead.
class OnboardingGate extends ConsumerStatefulWidget {
  const OnboardingGate({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends ConsumerState<OnboardingGate> {
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(preferencesProvider, (_, next) {
      final prefs = next.value;
      if (prefs == null || _checked) return;
      _checked = true;
      unawaited(_check(prefs));
    }, fireImmediately: true);
  }

  Future<void> _check(UserPreferences prefs) async {
    if (prefs.onboardingDone) return;
    final settings = ref.read(settingsRepositoryProvider);
    if (await settings.hasUserData()) {
      await settings.update((p) => p.copyWith(onboardingDone: true));
      return;
    }
    if (!mounted) return;
    ref.read(appRouterProvider).go(AppRoutes.welcome);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
