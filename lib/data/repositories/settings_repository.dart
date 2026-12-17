import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/domain/settings/preferences.dart';

/// Reads/writes [UserPreferences] in the key/value table `app_settings`.
class SettingsRepository {
  SettingsRepository(this._db);

  final AppDatabase _db;

  Stream<UserPreferences> watch() =>
      _db.select(_db.appSettings).watch().map(_toPreferences);

  Future<UserPreferences> get() =>
      _db.select(_db.appSettings).get().then(_toPreferences);

  /// Stores all values of [preferences].
  Future<void> save(UserPreferences preferences) => _db.batch((b) {
    b.insertAllOnConflictUpdate(_db.appSettings, [
      for (final MapEntry(:key, :value) in preferences.toStorage().entries)
        AppSettingsCompanion.insert(key: key, value: value),
    ]);
  });

  /// Applies [change] to the currently stored preferences.
  Future<void> update(
    UserPreferences Function(UserPreferences current) change,
  ) async => save(change(await get()));

  /// Whether the user already has plans or trainings (an update from an
  /// older version or a restored backup): then the welcome intro is skipped.
  Future<bool> hasUserData() async {
    final plan = await (_db.select(_db.workoutPlans)..limit(1)).get();
    if (plan.isNotEmpty) return true;
    final session = await (_db.select(_db.workoutSessions)..limit(1)).get();
    return session.isNotEmpty;
  }

  /// Raw key/value pairs (for the backup).
  Future<Map<String, String>> getRaw() async => {
    for (final r in await _db.select(_db.appSettings).get()) r.key: r.value,
  };

  static UserPreferences _toPreferences(List<AppSettingRow> rows) =>
      UserPreferences.fromStorage({for (final r in rows) r.key: r.value});
}
