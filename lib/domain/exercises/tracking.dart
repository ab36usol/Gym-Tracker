/// What is logged per set of an exercise.
///
/// [name] is persisted in the database – never rename existing values.
enum ExerciseTracking {
  /// Weight × reps (default, strength exercises).
  weightReps('Gewicht × Wiederholungen'),

  /// Time only, e.g. plank or wall sit (stopwatch in the set).
  duration('Dauer'),

  /// Time plus optional distance in km, e.g. running, cycling, rowing.
  cardio('Dauer + Distanz');

  const ExerciseTracking(this.label);

  /// German display name.
  final String label;

  /// Sets are timed (duration/distance instead of weight × reps).
  bool get isTimed => this != weightReps;

  /// Distance can be logged.
  bool get hasDistance => this == cardio;

  static ExerciseTracking? tryParse(String value) {
    for (final t in values) {
      if (t.name == value) return t;
    }
    return null;
  }
}

/// Set duration: "0:45 min", "20:00 min", "1:05:00 h".
String formatSetDuration(int seconds) {
  final safe = seconds < 0 ? 0 : seconds;
  final h = safe ~/ 3600;
  final m = (safe % 3600) ~/ 60;
  final s = (safe % 60).toString().padLeft(2, '0');
  if (h > 0) return '$h:${m.toString().padLeft(2, '0')}:$s h';
  return '$m:$s min';
}

/// Duration for an input field: "0:45", "20:00", "1:05:00".
String formatDurationInput(int seconds) {
  final text = formatSetDuration(seconds);
  return text.substring(0, text.lastIndexOf(' '));
}

/// Parses a duration typed by the user: "1:30" (min:s), "1:05:00"
/// (h:min:s) or a plain number in [plainUnit] (seconds for holds, minutes
/// for cardio). Null for empty/invalid input.
int? parseDurationInput(String input, {required Duration plainUnit}) {
  final text = input.trim();
  if (text.isEmpty) return null;
  final parts = text.split(':');
  if (parts.length > 3) return null;
  final numbers = <int>[];
  for (final p in parts) {
    final n = int.tryParse(p.trim());
    if (n == null || n < 0) return null;
    numbers.add(n);
  }
  if (numbers.length == 1) return numbers.single * plainUnit.inSeconds;
  // Seconds (and minutes after hours) must be below 60.
  if (numbers.skip(1).any((n) => n >= 60)) return null;
  return numbers.fold<int>(0, (sum, n) => sum * 60 + n);
}

/// Unit of a plain number typed into the duration field.
Duration plainDurationUnit(ExerciseTracking tracking) =>
    tracking == ExerciseTracking.cardio
    ? const Duration(minutes: 1)
    : const Duration(seconds: 1);

/// Distance: "5 km", "5,25 km", "0,4 km".
String formatDistance(int meters) => '${formatDistanceInput(meters)} km';

/// Distance for an input field in km: "5", "5,25" (max. 2 decimals).
String formatDistanceInput(int meters) {
  final tens = (meters / 10).round(); // 10 m steps
  final km = tens ~/ 100;
  final rest = tens % 100;
  if (rest == 0) return '$km';
  final decimals = rest.toString().padLeft(2, '0');
  return '$km,${decimals.endsWith('0') ? decimals[0] : decimals}';
}

/// Parses km typed by the user ("5,2", "5.25") into metres. Null for
/// empty/invalid/negative input or more than 1000 km.
int? parseDistanceInput(String input) {
  final text = input.trim().replaceAll(',', '.');
  if (text.isEmpty) return null;
  final km = double.tryParse(text);
  if (km == null || km.isNaN || km < 0 || km > 1000) return null;
  return (km * 1000).round();
}

/// Average pace for running-like cardio: "5:30 min/km"; null without
/// distance.
String? formatPace(int seconds, int? meters) {
  if (meters == null || meters <= 0 || seconds <= 0) return null;
  final perKm = (seconds * 1000 / meters).round();
  return '${perKm ~/ 60}:${(perKm % 60).toString().padLeft(2, '0')} min/km';
}
