/// Ready-made training plans that can be copied into the user's plans and
/// adapted. Exercises reference built-in exercises by their stable seed key
/// (`assets/seed/exercises.json`); a test checks that every key exists.
library;

/// One exercise of a template day with its targets.
class TemplateExercise {
  const TemplateExercise(
    this.seedKey, {
    required this.sets,
    required this.reps,
    required this.restSeconds,
  });

  final String seedKey;
  final int sets;
  final int reps;
  final int restSeconds;
}

class TemplateDay {
  const TemplateDay(this.name, this.exercises);

  final String name;
  final List<TemplateExercise> exercises;
}

class PlanTemplate {
  const PlanTemplate({
    required this.key,
    required this.name,
    required this.level,
    required this.frequency,
    required this.description,
    required this.days,
  });

  /// Stable id (tests, widget keys).
  final String key;
  final String name;

  /// "Einsteiger", "Fortgeschritten", ...
  final String level;

  /// How often to train, e.g. "3× pro Woche".
  final String frequency;
  final String description;
  final List<TemplateDay> days;

  int get exerciseCount => days.fold(0, (n, d) => n + d.exercises.length);

  /// Stored as the plan's note when the template is copied.
  String get note => '$frequency. $description';
}

const _compound = 150;
const _heavy = 180;
const _medium = 120;
const _accessory = 90;
const _small = 60;

/// The templates offered on the plans page and in the welcome flow.
const List<PlanTemplate> kPlanTemplates = [
  PlanTemplate(
    key: 'full_body',
    name: 'Ganzkörper',
    level: 'Einsteiger',
    frequency: '3× pro Woche',
    description:
        'Tag A und B abwechselnd, mit mindestens einem Ruhetag dazwischen. '
        'Ideal zum Einstieg: jeder Muskel wird mehrmals pro Woche trainiert.',
    days: [
      TemplateDay('Ganzkörper A', [
        TemplateExercise('squat', sets: 3, reps: 8, restSeconds: _compound),
        TemplateExercise(
          'bench_press',
          sets: 3,
          reps: 8,
          restSeconds: _compound,
        ),
        TemplateExercise(
          'seated_cable_row',
          sets: 3,
          reps: 10,
          restSeconds: _accessory,
        ),
        TemplateExercise(
          'lateral_raise',
          sets: 3,
          reps: 12,
          restSeconds: _small,
        ),
        TemplateExercise('crunch', sets: 3, reps: 15, restSeconds: _small),
      ]),
      TemplateDay('Ganzkörper B', [
        TemplateExercise(
          'romanian_deadlift',
          sets: 3,
          reps: 10,
          restSeconds: _compound,
        ),
        TemplateExercise(
          'overhead_press',
          sets: 3,
          reps: 8,
          restSeconds: _medium,
        ),
        TemplateExercise(
          'lat_pulldown',
          sets: 3,
          reps: 10,
          restSeconds: _accessory,
        ),
        TemplateExercise('leg_press', sets: 3, reps: 12, restSeconds: _medium),
        TemplateExercise(
          'dumbbell_curl',
          sets: 3,
          reps: 12,
          restSeconds: _small,
        ),
      ]),
    ],
  ),
  PlanTemplate(
    key: 'upper_lower',
    name: 'Oberkörper / Unterkörper',
    level: 'Leicht fortgeschritten',
    frequency: '4× pro Woche',
    description:
        'Oberkörper und Unterkörper im Wechsel, z. B. Mo, Di, Do, Fr. '
        'Mehr Volumen pro Muskel als Ganzkörper, jeder Muskel 2× pro Woche.',
    days: [
      TemplateDay('Oberkörper A', [
        TemplateExercise('bench_press', sets: 4, reps: 6, restSeconds: _heavy),
        TemplateExercise(
          'barbell_row',
          sets: 4,
          reps: 8,
          restSeconds: _compound,
        ),
        TemplateExercise(
          'overhead_press',
          sets: 3,
          reps: 8,
          restSeconds: _medium,
        ),
        TemplateExercise(
          'lat_pulldown',
          sets: 3,
          reps: 10,
          restSeconds: _accessory,
        ),
        TemplateExercise(
          'barbell_curl',
          sets: 3,
          reps: 10,
          restSeconds: _small,
        ),
        TemplateExercise(
          'triceps_pushdown',
          sets: 3,
          reps: 12,
          restSeconds: _small,
        ),
      ]),
      TemplateDay('Unterkörper A', [
        TemplateExercise('squat', sets: 4, reps: 6, restSeconds: _heavy),
        TemplateExercise(
          'romanian_deadlift',
          sets: 3,
          reps: 8,
          restSeconds: _compound,
        ),
        TemplateExercise('leg_press', sets: 3, reps: 10, restSeconds: _medium),
        TemplateExercise(
          'lying_leg_curl',
          sets: 3,
          reps: 12,
          restSeconds: _accessory,
        ),
        TemplateExercise(
          'standing_calf_raise',
          sets: 4,
          reps: 12,
          restSeconds: _small,
        ),
      ]),
      TemplateDay('Oberkörper B', [
        TemplateExercise(
          'incline_dumbbell_press',
          sets: 4,
          reps: 8,
          restSeconds: _medium,
        ),
        TemplateExercise('pull_up', sets: 4, reps: 8, restSeconds: _medium),
        TemplateExercise(
          'dumbbell_shoulder_press',
          sets: 3,
          reps: 10,
          restSeconds: _accessory,
        ),
        TemplateExercise(
          'seated_cable_row',
          sets: 3,
          reps: 10,
          restSeconds: _accessory,
        ),
        TemplateExercise('hammer_curl', sets: 3, reps: 12, restSeconds: _small),
        TemplateExercise(
          'overhead_triceps_extension',
          sets: 3,
          reps: 12,
          restSeconds: _small,
        ),
      ]),
      TemplateDay('Unterkörper B', [
        TemplateExercise('deadlift', sets: 3, reps: 5, restSeconds: _heavy),
        TemplateExercise(
          'bulgarian_split_squat',
          sets: 3,
          reps: 10,
          restSeconds: _accessory,
        ),
        TemplateExercise(
          'leg_extension',
          sets: 3,
          reps: 12,
          restSeconds: _accessory,
        ),
        TemplateExercise(
          'seated_leg_curl',
          sets: 3,
          reps: 12,
          restSeconds: _accessory,
        ),
        TemplateExercise(
          'hanging_leg_raise',
          sets: 3,
          reps: 12,
          restSeconds: _small,
        ),
      ]),
    ],
  ),
  PlanTemplate(
    key: 'push_pull_legs',
    name: 'Push / Pull / Beine',
    level: 'Fortgeschritten',
    frequency: '3–6× pro Woche',
    description:
        'Drücken, Ziehen und Beine an getrennten Tagen. 3 Trainings pro '
        'Woche für Einsteiger, oder den Zyklus zweimal durchlaufen.',
    days: [
      TemplateDay('Push', [
        TemplateExercise(
          'bench_press',
          sets: 4,
          reps: 8,
          restSeconds: _compound,
        ),
        TemplateExercise(
          'incline_dumbbell_press',
          sets: 3,
          reps: 10,
          restSeconds: _medium,
        ),
        TemplateExercise(
          'overhead_press',
          sets: 3,
          reps: 8,
          restSeconds: _medium,
        ),
        TemplateExercise(
          'lateral_raise',
          sets: 4,
          reps: 12,
          restSeconds: _small,
        ),
        TemplateExercise(
          'triceps_pushdown',
          sets: 3,
          reps: 12,
          restSeconds: _small,
        ),
        TemplateExercise(
          'overhead_triceps_extension',
          sets: 3,
          reps: 12,
          restSeconds: _small,
        ),
      ]),
      TemplateDay('Pull', [
        TemplateExercise(
          'barbell_row',
          sets: 4,
          reps: 8,
          restSeconds: _compound,
        ),
        TemplateExercise(
          'lat_pulldown',
          sets: 3,
          reps: 10,
          restSeconds: _accessory,
        ),
        TemplateExercise(
          'seated_cable_row',
          sets: 3,
          reps: 10,
          restSeconds: _accessory,
        ),
        TemplateExercise('face_pull', sets: 3, reps: 15, restSeconds: _small),
        TemplateExercise(
          'barbell_curl',
          sets: 3,
          reps: 10,
          restSeconds: _small,
        ),
        TemplateExercise('hammer_curl', sets: 3, reps: 12, restSeconds: _small),
      ]),
      TemplateDay('Beine', [
        TemplateExercise('squat', sets: 4, reps: 8, restSeconds: _heavy),
        TemplateExercise(
          'romanian_deadlift',
          sets: 3,
          reps: 10,
          restSeconds: _compound,
        ),
        TemplateExercise('leg_press', sets: 3, reps: 12, restSeconds: _medium),
        TemplateExercise(
          'lying_leg_curl',
          sets: 3,
          reps: 12,
          restSeconds: _accessory,
        ),
        TemplateExercise(
          'standing_calf_raise',
          sets: 4,
          reps: 12,
          restSeconds: _small,
        ),
      ]),
    ],
  ),
];
