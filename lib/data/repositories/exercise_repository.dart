import 'package:drift/drift.dart';
import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/exercises/tracking.dart';
import 'package:gym_tracker/domain/exercises/video_link.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';

/// Exercise library (built-in + custom). Filtering/search happens in the
/// domain (`filterExercises`) on the watched list – the library is small.
class ExerciseRepository {
  ExerciseRepository(this._db);

  final AppDatabase _db;

  /// All exercises with their muscles, sorted by name.
  Stream<List<Exercise>> watchAll({bool includeArchived = false}) =>
      _exerciseQuery(includeArchived: includeArchived).watch().map(_group);

  Future<List<Exercise>> getAll({bool includeArchived = false}) =>
      _exerciseQuery(includeArchived: includeArchived).get().then(_group);

  Stream<Exercise?> watchById(int id) => _exerciseQuery(
    includeArchived: true,
    id: id,
  ).watch().map((rows) => _group(rows).firstOrNull);

  Future<Exercise?> getById(int id) => _exerciseQuery(
    includeArchived: true,
    id: id,
  ).get().then((rows) => _group(rows).firstOrNull);

  /// Creates a custom exercise and returns its id.
  Future<int> createCustom({
    required String name,
    required Equipment equipment,
    required Map<MuscleId, MuscleRole> muscles,
    String? description,
    String? videoUrl,
    ExerciseTracking tracking = ExerciseTracking.weightReps,
  }) {
    _validate(name, muscles);
    final url = normalizeVideoUrl(videoUrl);
    return _db.transaction(() async {
      final id = await _db
          .into(_db.exercises)
          .insert(
            ExercisesCompanion.insert(
              name: name.trim(),
              description: Value(_blankToNull(description)),
              equipment: equipment,
              isCustom: const Value(true),
              videoUrl: Value(url),
              tracking: Value(tracking),
            ),
          );
      await _replaceMuscles(id, muscles);
      return id;
    });
  }

  /// Updates name, description, equipment, video link and muscles of
  /// [exercise]. Throws [FormatException] for an invalid video link.
  /// The tracking is fixed at creation (logged sets depend on it).
  Future<void> update(Exercise exercise) {
    _validate(exercise.name, exercise.muscles);
    final url = normalizeVideoUrl(exercise.videoUrl);
    return _db.transaction(() async {
      await (_db.update(
        _db.exercises,
      )..where((e) => e.id.equals(exercise.id))).write(
        ExercisesCompanion(
          name: Value(exercise.name.trim()),
          description: Value(_blankToNull(exercise.description)),
          equipment: Value(exercise.equipment),
          isArchived: Value(exercise.isArchived),
          videoUrl: Value(url),
        ),
      );
      await _replaceMuscles(exercise.id, exercise.muscles);
    });
  }

  /// Archived exercises disappear from the library but keep their history.
  Future<void> setArchived(int id, {required bool archived}) =>
      (_db.update(_db.exercises)..where((e) => e.id.equals(id))).write(
        ExercisesCompanion(isArchived: Value(archived)),
      );

  // ---------------------------------------------------------------------------

  JoinedSelectStatement<HasResultSet, dynamic> _exerciseQuery({
    required bool includeArchived,
    int? id,
  }) {
    final e = _db.exercises;
    final em = _db.exerciseMuscles;
    final query = _db.select(e).join([
      leftOuterJoin(em, em.exerciseId.equalsExp(e.id)),
    ]);
    if (!includeArchived) query.where(e.isArchived.equals(false));
    if (id != null) query.where(e.id.equals(id));
    query.orderBy([OrderingTerm.asc(e.name), OrderingTerm.asc(e.id)]);
    return query;
  }

  List<Exercise> _group(List<TypedResult> rows) {
    final byId = <int, ({ExerciseRow row, Map<MuscleId, MuscleRole> m})>{};
    for (final r in rows) {
      final ex = r.readTable(_db.exercises);
      final entry = byId.putIfAbsent(ex.id, () => (row: ex, m: {}));
      final link = r.readTableOrNull(_db.exerciseMuscles);
      if (link != null) entry.m[link.muscleId] = link.role;
    }
    return [
      for (final v in byId.values)
        Exercise(
          id: v.row.id,
          name: v.row.name,
          description: v.row.description,
          equipment: v.row.equipment,
          isCustom: v.row.isCustom,
          isArchived: v.row.isArchived,
          seedKey: v.row.seedKey,
          videoUrl: v.row.videoUrl,
          tracking: v.row.tracking,
          muscles: Map.unmodifiable(v.m),
        ),
    ];
  }

  Future<void> _replaceMuscles(
    int exerciseId,
    Map<MuscleId, MuscleRole> muscles,
  ) async {
    await (_db.delete(
      _db.exerciseMuscles,
    )..where((m) => m.exerciseId.equals(exerciseId))).go();
    await _db.batch((b) {
      b.insertAll(_db.exerciseMuscles, [
        for (final MapEntry(key: muscle, value: role) in muscles.entries)
          ExerciseMusclesCompanion.insert(
            exerciseId: exerciseId,
            muscleId: muscle,
            role: role,
          ),
      ]);
    });
  }

  static void _validate(String name, Map<MuscleId, MuscleRole> muscles) {
    if (name.trim().isEmpty) {
      throw ArgumentError.value(name, 'name', 'must not be empty');
    }
    if (!muscles.containsValue(MuscleRole.primary)) {
      throw ArgumentError.value(
        muscles,
        'muscles',
        'needs at least one primary muscle',
      );
    }
  }

  static String? _blankToNull(String? s) =>
      (s == null || s.trim().isEmpty) ? null : s.trim();
}
