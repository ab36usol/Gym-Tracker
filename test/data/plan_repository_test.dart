import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/data/repositories/plan_repository.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:gym_tracker/domain/plans/plan_templates.dart';

import 'test_database.dart';

void main() {
  late AppDatabase db;
  late PlanRepository repo;
  late int bench;
  late int squat;
  late int row;

  setUp(() async {
    db = createTestDatabase();
    repo = PlanRepository(db);
    bench = await seededExerciseId(db, 'bench_press');
    squat = await seededExerciseId(db, 'squat');
    row = await seededExerciseId(db, 'barbell_row');
  });
  tearDown(() => db.close());

  test('create, rename and list plans (sorted by name)', () async {
    final b = await repo.createPlan('  Upper/Lower ');
    await repo.createPlan('Ganzkörper');
    await repo.updatePlan(b, name: 'Oberkörper/Unterkörper', note: 'Notiz');

    final plans = await repo.getPlans();
    expect(plans.map((p) => p.name), ['Ganzkörper', 'Oberkörper/Unterkörper']);
    expect(plans.last.note, 'Notiz');
    expect(() => repo.createPlan('   '), throwsArgumentError);
  });

  test('days and exercises keep their order and can be reordered', () async {
    final plan = await repo.createPlan('PPL');
    final push = await repo.addDay(plan, 'Push');
    final pull = await repo.addDay(plan, 'Pull');
    final legs = await repo.addDay(plan, 'Beine');

    final e1 = await repo.addExercise(push, bench, targetWeight: 60);
    final e2 = await repo.addExercise(push, squat, targetReps: null);
    final e3 = await repo.addExercise(push, row, restSeconds: 120);

    var p = (await repo.getPlan(plan))!;
    expect(p.days.map((d) => d.name), ['Push', 'Pull', 'Beine']);
    expect(p.days.first.exercises.map((e) => e.id), [e1, e2, e3]);
    final first = p.days.first.exercises.first;
    expect(first.targetSets, 3);
    expect(first.targetReps, 10);
    expect(first.targetWeight, 60);
    expect(p.days.first.exercises[1].targetReps, isNull);

    await repo.reorderDays([legs, push, pull]);
    await repo.reorderExercises([e3, e1, e2]);
    await repo.renameDay(legs, 'Legs');

    p = (await repo.getPlan(plan))!;
    expect(p.days.map((d) => d.name), ['Legs', 'Push', 'Pull']);
    final day = (await repo.getDay(push))!;
    expect(day.exercises.map((e) => e.id), [e3, e1, e2]);
    expect(day.exercises.map((e) => e.position), [0, 1, 2]);
  });

  test('updateTargets, removeExercise and restSecondsFor', () async {
    final plan = await repo.createPlan('P');
    final day = await repo.addDay(plan, 'A');
    final id = await repo.addExercise(day, bench);

    final t = (await repo.getDay(day))!.exercises.single;
    await repo.updateTargets(
      t.copyWith(
        targetSets: 5,
        targetReps: 5,
        targetWeight: 100,
        restSeconds: 180,
      ),
    );
    final updated = (await repo.getDay(day))!.exercises.single;
    expect(updated.targetSets, 5);
    expect(updated.targetWeight, 100);
    expect(await repo.restSecondsFor(day, bench), 180);
    expect(await repo.restSecondsFor(day, squat), isNull);
    expect(
      () => repo.updateTargets(t.copyWith(targetSets: 0)),
      throwsArgumentError,
    );

    await repo.removeExercise(id);
    expect((await repo.getDay(day))!.exercises, isEmpty);
  });

  test('deleting a plan cascades but keeps finished workouts', () async {
    final plan = await repo.createPlan('P');
    final day = await repo.addDay(plan, 'A');
    await repo.addExercise(day, bench);

    final workouts = WorkoutRepository(
      db,
      clock: () => DateTime(2026, 12, 16, 18),
    );
    final session = await workouts.startSession(planDayId: day);
    await workouts.addSet(
      sessionId: session,
      exerciseId: bench,
      reps: 10,
      weight: 60,
    );
    await workouts.finishSession(session);

    await repo.deletePlan(plan);
    expect(await repo.getPlans(), isEmpty);
    expect(await repo.getDay(day), isNull);
    expect(await db.select(db.planExercises).get(), isEmpty);

    final kept = (await workouts.getSessionDetails(session))!;
    expect(kept.session.planDayId, isNull);
    expect(kept.sets, hasLength(1));
  });

  test('watchPlans emits on changes', () async {
    final stream = repo.watchPlans();
    final expectation = expectLater(
      stream.map((p) => p.map((x) => x.name).toList()),
      emitsInOrder([
        isEmpty,
        ['A'],
      ]),
    );
    await Future<void>.delayed(Duration.zero);
    await repo.createPlan('A');
    await expectation;
  });

  test('createPlanFromTemplate copies days, exercises and targets', () async {
    final template = kPlanTemplates.firstWhere((t) => t.key == 'full_body');
    final id = await repo.createPlanFromTemplate(template);
    final plan = (await repo.getPlan(id))!;
    expect(plan.name, 'Ganzkörper');
    expect(plan.note, template.note);
    expect(plan.days.map((d) => d.name), ['Ganzkörper A', 'Ganzkörper B']);
    final a = plan.days.first.exercises;
    expect(a, hasLength(5));
    expect(a.first.exerciseId, squat);
    expect(a.first.position, 0);
    expect(
      (a.first.targetSets, a.first.targetReps, a.first.targetWeight),
      (3, 8, null),
    );
    expect(a.first.restSeconds, 150);
    expect(a[1].exerciseId, bench);
  });

  test('createPlanFromTemplate skips exercises that no longer exist', () async {
    await (db.delete(db.exercises)..where((e) => e.id.equals(bench))).go();
    const template = PlanTemplate(
      key: 'test',
      name: 'Test',
      level: 'Einsteiger',
      frequency: '2× pro Woche',
      description: 'Beschreibung',
      days: [
        TemplateDay('Tag', [
          TemplateExercise('bench_press', sets: 3, reps: 8, restSeconds: 90),
          TemplateExercise('barbell_row', sets: 3, reps: 10, restSeconds: 90),
        ]),
      ],
    );
    final plan = (await repo.getPlan(
      await repo.createPlanFromTemplate(template),
    ))!;
    final exercises = plan.days.single.exercises;
    expect(exercises.map((e) => (e.exerciseId, e.position)), [(row, 0)]);
  });
}
