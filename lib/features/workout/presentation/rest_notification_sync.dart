import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker/core/platform/rest_notifications.dart';
import 'package:gym_tracker/core/utils/clock.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/workout/workout_logic.dart';
import 'package:gym_tracker/features/workout/application/workout_providers.dart';
import 'package:material_ui/material_ui.dart';

/// Hands the running rest timer to the system notifications while the app
/// is not visible (screen locked, other app): countdown + "Pause vorbei".
/// Back in the app, the in-app timer takes over and they are removed.
///
/// Also asks for the notification permission when the first rest of an app
/// run starts (Android shows that dialog at most twice).
class RestNotificationSync extends ConsumerStatefulWidget {
  const RestNotificationSync({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<RestNotificationSync> createState() =>
      _RestNotificationSyncState();
}

class _RestNotificationSyncState extends ConsumerState<RestNotificationSync> {
  late final AppLifecycleListener _lifecycle;
  bool _hidden = false;
  bool _scheduled = false;
  bool _permissionRequested = false;

  RestNotifications get _notifications => ref.read(restNotificationsProvider);

  bool get _enabled {
    final prefs = ref.read(preferencesProvider).value;
    return (prefs?.restTimerEnabled ?? true) &&
        (prefs?.restNotifications ?? true);
  }

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: _onHide, onShow: _onShow);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _onHide() {
    _hidden = true;
    final endsAt = restNotificationTime(
      ref.read(restTimerControllerProvider),
      ref.read(clockProvider).now(),
      enabled: _enabled,
    );
    if (endsAt != null) {
      _scheduled = true;
      unawaited(_notifications.schedule(endsAt));
    }
  }

  void _onShow() {
    _hidden = false;
    _cancel();
  }

  void _cancel() {
    if (!_scheduled) return;
    _scheduled = false;
    unawaited(_notifications.cancel());
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(restTimerControllerProvider, (previous, next) {
      if (next == null) {
        // Rest skipped or workout finished (e.g. from a notification later).
        _cancel();
      } else if (previous == null &&
          !_permissionRequested &&
          !_hidden &&
          _enabled &&
          _notifications.isSupported) {
        _permissionRequested = true;
        unawaited(_notifications.requestPermission());
      }
    });
    return widget.child;
  }
}
