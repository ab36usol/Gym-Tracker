import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/plans/plan_templates.dart';

void main() {
  test('templates only use built-in exercises (seed keys)', () async {
    final seed = jsonDecode(
      await File('assets/seed/exercises.json').readAsString(),
    ) as Object;
    final list = seed is Map ? seed['exercises'] as List : seed as List;
    final seedKeys = {for (final e in list) (e as Map)['key'] as String};
    for (final t in kPlanTemplates) {
      for (final d in t.days) {
        for (final e in d.exercises) {
          expect(seedKeys, contains(e.seedKey), reason: '${t.key}/${d.name}');
        }
      }
    }
  });

  test('templates are complete and sensible', () {
    expect(
      kPlanTemplates.map((t) => t.key).toSet(),
      hasLength(kPlanTemplates.length),
    );
    expect(kPlanTemplates.map((t) => t.key), [
      'full_body',
      'upper_lower',
      'push_pull_legs',
    ]);
    for (final t in kPlanTemplates) {
      expect(t.days, isNotEmpty, reason: t.key);
      expect(t.description, isNotEmpty, reason: t.key);
      expect(t.days.map((d) => d.name).toSet(), hasLength(t.days.length));
      for (final d in t.days) {
        expect(d.exercises.length, inInclusiveRange(4, 7), reason: d.name);
        // No exercise twice on the same day.
        expect(
          d.exercises.map((e) => e.seedKey).toSet(),
          hasLength(d.exercises.length),
          reason: d.name,
        );
        for (final e in d.exercises) {
          expect(e.sets, inInclusiveRange(2, 5));
          expect(e.reps, inInclusiveRange(5, 20));
          expect(e.restSeconds, inInclusiveRange(45, 240));
        }
      }
      // Avoid glyphs missing in the bundled fonts.
      final texts = [t.name, t.description, t.frequency, t.level, t.note];
      for (final text in texts) {
        expect(text, isNot(contains('→')));
      }
    }
  });

  test('note combines frequency and description', () {
    final t = kPlanTemplates.first;
    expect(t.note, startsWith('3× pro Woche. Tag A und B'));
    expect(t.exerciseCount, 10);
  });
}
