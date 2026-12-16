import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker/core/utils/clock.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/features/workout/application/workout_providers.dart';
import 'package:material_ui/material_ui.dart';

/// Bottom bar with the rest countdown. Hidden when no rest is running.
class RestTimerBar extends ConsumerWidget {
  const RestTimerBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timer = ref.watch(restTimerControllerProvider);
    if (timer == null) return const SizedBox.shrink();

    // Signal the end of the rest exactly once (transition running → done).
    ref.listen(clockTickProvider, (prev, next) {
      final before = prev?.value;
      final now = next.value;
      if (before == null || now == null) return;
      if (!timer.isFinished(before) && timer.isFinished(now)) {
        unawaited(HapticFeedback.heavyImpact());
        unawaited(SystemSound.play(SystemSoundType.alert));
      }
    });

    final now = ref.watch(clockTickProvider).value ?? DateTime.now();
    final controller = ref.read(restTimerControllerProvider.notifier);
    final finished = timer.isFinished(now);
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: finished ? scheme.tertiaryContainer : scheme.secondaryContainer,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LinearProgressIndicator(value: timer.progress(now)),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
              child: Row(
                children: [
                  Icon(finished ? Icons.notifications_active : Icons.timer),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      finished
                          ? 'Pause vorbei – nächster Satz!'
                          : 'Pause ${formatCountdown(timer.remaining(now))}',
                      key: const Key('restTimerText'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  if (!finished) ...[
                    TextButton(
                      onPressed: () =>
                          controller.adjust(const Duration(seconds: -15)),
                      child: const Text('−15'),
                    ),
                    TextButton(
                      onPressed: () =>
                          controller.adjust(const Duration(seconds: 15)),
                      child: const Text('+15'),
                    ),
                  ],
                  TextButton(
                    key: const Key('restTimerClose'),
                    onPressed: controller.stop,
                    child: Text(finished ? 'OK' : 'Überspringen'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
