import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker/core/platform/reminder_scheduler.dart';
import 'package:gym_tracker/domain/reminders/training_reminders.dart';
import 'package:gym_tracker/features/reminders/application/reminder_providers.dart';
import 'package:material_ui/material_ui.dart';

/// Keeps the system reminders for planned trainings in sync with the
/// calendar and the settings: every change (new plan, training done,
/// setting) replaces the pending reminders.
///
/// Asks once per app run for the notification permission when there is
/// something to remind of.
class ReminderSync extends ConsumerStatefulWidget {
  const ReminderSync({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<ReminderSync> createState() => _ReminderSyncState();
}

bool _sameReminders(List<TrainingReminder> a, List<TrainingReminder> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

class _ReminderSyncState extends ConsumerState<ReminderSync> {
  List<TrainingReminder>? _synced;
  bool _permissionRequested = false;

  void _sync(List<TrainingReminder>? reminders) {
    final scheduler = ref.read(reminderSchedulerProvider);
    if (reminders == null || !scheduler.isSupported) return;
    final synced = _synced;
    if (synced != null && _sameReminders(synced, reminders)) return;
    _synced = reminders;
    if (reminders.isNotEmpty && !_permissionRequested) {
      _permissionRequested = true;
      unawaited(scheduler.requestPermission());
    }
    unawaited(scheduler.sync(reminders));
  }

  @override
  void initState() {
    super.initState();
    // First sync once the data is loaded (listen only reports changes).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync(ref.read(pendingRemindersProvider));
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(pendingRemindersProvider, (_, next) => _sync(next));
    return widget.child;
  }
}
