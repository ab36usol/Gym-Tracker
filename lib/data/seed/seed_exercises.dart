import 'dart:convert';

import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/exercises/tracking.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';

/// Loads the raw seed JSON (asset bundle in the app, file in tests).
typedef SeedJsonLoader = Future<String> Function();

/// Asset path of the built-in exercise library.
const String kExerciseSeedAsset = 'assets/seed/exercises.json';

/// A built-in exercise from `assets/seed/exercises.json`.
class SeedExercise {
  const SeedExercise({
    required this.key,
    required this.name,
    required this.equipment,
    required this.muscles,
    this.description,
    this.tracking = ExerciseTracking.weightReps,
  });

  final String key;
  final String name;
  final String? description;
  final Equipment equipment;
  final Map<MuscleId, MuscleRole> muscles;

  /// Optional `"tracking"` in the seed (default: weight × reps).
  final ExerciseTracking tracking;
}

/// Parses and validates the seed file. Throws [FormatException] on any
/// unknown muscle/equipment, duplicate key, or exercise without a primary
/// muscle – so broken seed data fails loudly in tests, not on a phone.
List<SeedExercise> parseSeedExercises(String source) {
  final root = jsonDecode(source);
  if (root is! Map<String, Object?> || root['exercises'] is! List<Object?>) {
    throw const FormatException('Seed: expected {"exercises": [...]}');
  }
  final keys = <String>{};
  final result = <SeedExercise>[];
  for (final raw in root['exercises']! as List<Object?>) {
    if (raw is! Map<String, Object?>) {
      throw const FormatException('Seed: exercise must be an object');
    }
    final key = _string(raw, 'key');
    if (!keys.add(key)) throw FormatException('Seed: duplicate key "$key"');

    final equipmentName = _string(raw, 'equipment');
    final equipment =
        Equipment.tryParse(equipmentName) ??
        (throw FormatException(
          'Seed "$key": unknown equipment $equipmentName',
        ));

    final muscles = <MuscleId, MuscleRole>{};
    void addMuscles(String field, MuscleRole role) {
      final list = raw[field] ?? const <Object?>[];
      if (list is! List<Object?>) {
        throw FormatException('Seed "$key": "$field" must be a list');
      }
      for (final name in list) {
        final muscle = name is String ? MuscleId.tryParse(name) : null;
        if (muscle == null) {
          throw FormatException('Seed "$key": unknown muscle $name');
        }
        if (muscles.containsKey(muscle)) {
          throw FormatException('Seed "$key": muscle $name listed twice');
        }
        muscles[muscle] = role;
      }
    }

    final trackingName = raw['tracking'] ?? ExerciseTracking.weightReps.name;
    final tracking = trackingName is String
        ? ExerciseTracking.tryParse(trackingName)
        : null;
    if (tracking == null) {
      throw FormatException('Seed "$key": unknown tracking $trackingName');
    }

    addMuscles('primary', MuscleRole.primary);
    addMuscles('secondary', MuscleRole.secondary);
    if (!muscles.containsValue(MuscleRole.primary)) {
      throw FormatException('Seed "$key": needs at least one primary muscle');
    }

    result.add(
      SeedExercise(
        key: key,
        name: _string(raw, 'name'),
        description: raw['description'] as String?,
        equipment: equipment,
        muscles: muscles,
        tracking: tracking,
      ),
    );
  }
  return result;
}

String _string(Map<String, Object?> map, String field) {
  final value = map[field];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Seed: missing/empty "$field" in $map');
  }
  return value;
}
