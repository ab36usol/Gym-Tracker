import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:gym_tracker/domain/reminders/training_reminders.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'reminder_scheduler.g.dart';

/// System notifications before planned trainings. Only Android supports
/// this; elsewhere [isSupported] is `false` and all calls do nothing.
abstract interface class ReminderScheduler {
  bool get isSupported;

  /// Asks for the notification permission (Android 13+; no-op if granted).
  Future<void> requestPermission();

  /// Replaces ALL pending reminders with [reminders] (empty = cancel all).
  Future<void> sync(List<TrainingReminder> reminders);
}

/// Android: `TrainingReminders.kt` (channel `gym_tracker/reminders`).
class MethodChannelReminderScheduler implements ReminderScheduler {
  const MethodChannelReminderScheduler([
    this._channel = const MethodChannel('gym_tracker/reminders'),
  ]);

  final MethodChannel _channel;

  @override
  bool get isSupported => true;

  @override
  Future<void> requestPermission() =>
      _channel.invokeMethod<void>('requestPermission');

  @override
  Future<void> sync(List<TrainingReminder> reminders) =>
      _channel.invokeMethod<void>('sync', <String, Object>{
        'reminders': [
          for (final r in reminders)
            <String, Object>{
              'id': r.id,
              'at': r.at.millisecondsSinceEpoch,
              'title': r.title,
              'body': r.body,
            },
        ],
      });
}

class NoopReminderScheduler implements ReminderScheduler {
  const NoopReminderScheduler();

  @override
  bool get isSupported => false;

  @override
  Future<void> requestPermission() async {}

  @override
  Future<void> sync(List<TrainingReminder> reminders) async {}
}

@Riverpod(keepAlive: true)
ReminderScheduler reminderScheduler(Ref ref) {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return const MethodChannelReminderScheduler();
  }
  return const NoopReminderScheduler();
}
