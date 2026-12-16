import 'package:drift/drift.dart';
import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/domain/calendar/calendar_logic.dart';
import 'package:gym_tracker/domain/calendar/calendar_models.dart';
import 'package:gym_tracker/domain/core/date_utils.dart';

/// Trainings entered in the calendar (date, optional time and plan day).
class ScheduleRepository {
  ScheduleRepository(this._db);

  final AppDatabase _db;

  /// Entries on days in [from, to), sorted by day and time.
  Stream<List<ScheduledWorkout>> watchBetween(DateTime from, DateTime to) =>
      _query(from, to).watch().map(_map);

  Future<List<ScheduledWorkout>> getBetween(DateTime from, DateTime to) =>
      _query(from, to).get().then(_map);

  /// Entries on a single day.
  Stream<List<ScheduledWorkout>> watchDay(DateTime day) =>
      watchBetween(dateOnly(day), nextDay(day));

  Future<int> add({
    required DateTime date,
    int? timeOfDayMinutes,
    int? planDayId,
    String? note,
  }) {
    _checkTime(timeOfDayMinutes);
    return _db
        .into(_db.scheduledWorkouts)
        .insert(
          ScheduledWorkoutsCompanion.insert(
            date: dateOnly(date),
            timeOfDayMinutes: Value(timeOfDayMinutes),
            planDayId: Value(planDayId),
            note: Value(_cleanNote(note)),
          ),
        );
  }

  /// Stores date, time, plan day and note of [w] (names are ignored).
  Future<void> update(ScheduledWorkout w) {
    _checkTime(w.timeOfDayMinutes);
    return (_db.update(
      _db.scheduledWorkouts,
    )..where((t) => t.id.equals(w.id))).write(
      ScheduledWorkoutsCompanion(
        date: Value(dateOnly(w.date)),
        timeOfDayMinutes: Value(w.timeOfDayMinutes),
        planDayId: Value(w.planDayId),
        note: Value(_cleanNote(w.note)),
      ),
    );
  }

  Future<void> delete(int id) =>
      (_db.delete(_db.scheduledWorkouts)..where((t) => t.id.equals(id))).go();

  JoinedSelectStatement<HasResultSet, dynamic> _query(
    DateTime from,
    DateTime to,
  ) {
    final w = _db.scheduledWorkouts;
    return _db.select(w).join([
        leftOuterJoin(_db.planDays, _db.planDays.id.equalsExp(w.planDayId)),
        leftOuterJoin(
          _db.workoutPlans,
          _db.workoutPlans.id.equalsExp(_db.planDays.planId),
        ),
      ])
      ..where(
        w.date.isBiggerOrEqualValue(dateOnly(from)) &
            w.date.isSmallerThanValue(dateOnly(to)),
      )
      ..orderBy([OrderingTerm.asc(w.date)]);
  }

  List<ScheduledWorkout> _map(List<TypedResult> rows) {
    final result = [
      for (final r in rows)
        _toModel(
          r.readTable(_db.scheduledWorkouts),
          r.readTableOrNull(_db.planDays),
          r.readTableOrNull(_db.workoutPlans),
        ),
    ];
    // Same day: by time (no time last).
    return result..sort(
      (a, b) =>
          a.date == b.date ? compareScheduled(a, b) : a.date.compareTo(b.date),
    );
  }

  static ScheduledWorkout _toModel(
    ScheduledWorkoutRow r,
    PlanDayRow? day,
    WorkoutPlanRow? plan,
  ) => ScheduledWorkout(
    id: r.id,
    date: r.date,
    timeOfDayMinutes: r.timeOfDayMinutes,
    planDayId: r.planDayId,
    planName: plan?.name,
    planDayName: day?.name,
    note: r.note,
  );

  static String? _cleanNote(String? note) {
    final t = note?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }

  static void _checkTime(int? minutes) {
    if (minutes != null && (minutes < 0 || minutes >= 24 * 60)) {
      throw ArgumentError.value(minutes, 'timeOfDayMinutes', 'out of range');
    }
  }
}
