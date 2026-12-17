import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'rest_notifications.g.dart';

/// System notifications for the rest timer while the app is not visible.
/// Only Android supports this; elsewhere [isSupported] is `false` and all
/// calls do nothing.
abstract interface class RestNotifications {
  bool get isSupported;

  /// Asks for the notification permission (Android 13+; no-op if granted).
  Future<void> requestPermission();

  /// Shows a countdown and notifies at [endsAt] (replaces earlier ones).
  Future<void> schedule(DateTime endsAt);

  /// Removes the countdown / "Pause vorbei" and the pending alarm.
  Future<void> cancel();
}

/// Android: `RestTimerNotifications.kt` (channel `gym_tracker/rest_timer`).
class MethodChannelRestNotifications implements RestNotifications {
  const MethodChannelRestNotifications([
    this._channel = const MethodChannel('gym_tracker/rest_timer'),
  ]);

  final MethodChannel _channel;

  @override
  bool get isSupported => true;

  @override
  Future<void> requestPermission() =>
      _channel.invokeMethod<void>('requestPermission');

  @override
  Future<void> schedule(DateTime endsAt) => _channel.invokeMethod<void>(
    'schedule',
    <String, Object>{'endsAt': endsAt.millisecondsSinceEpoch},
  );

  @override
  Future<void> cancel() => _channel.invokeMethod<void>('cancel');
}

class NoopRestNotifications implements RestNotifications {
  const NoopRestNotifications();

  @override
  bool get isSupported => false;

  @override
  Future<void> requestPermission() async {}

  @override
  Future<void> schedule(DateTime endsAt) async {}

  @override
  Future<void> cancel() async {}
}

@Riverpod(keepAlive: true)
RestNotifications restNotifications(Ref ref) {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return const MethodChannelRestNotifications();
  }
  return const NoopRestNotifications();
}
