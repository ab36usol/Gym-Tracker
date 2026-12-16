import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'clock.g.dart';

/// Source of the current time. Override in tests for deterministic times.
class Clock {
  const Clock();

  DateTime now() => DateTime.now();
}

@Riverpod(keepAlive: true)
Clock clock(Ref ref) => const Clock();

/// Emits the current time immediately and then once per second.
/// Drives the workout duration and the rest timer. Tests override it with a
/// finite stream so `pumpAndSettle` can settle.
@riverpod
Stream<DateTime> clockTick(Ref ref) async* {
  final clock = ref.watch(clockProvider);
  yield clock.now();
  yield* Stream.periodic(const Duration(seconds: 1), (_) => clock.now());
}
