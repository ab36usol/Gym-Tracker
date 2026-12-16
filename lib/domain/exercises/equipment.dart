/// Equipment used by an exercise.
///
/// [name] is persisted in the database – never rename existing values.
enum Equipment {
  barbell('Langhantel'),
  dumbbell('Kurzhantel'),
  ezBar('SZ-Stange'),
  machine('Maschine'),
  cable('Kabelzug'),
  bodyweight('Körpergewicht'),
  kettlebell('Kettlebell'),
  band('Widerstandsband'),
  other('Sonstiges');

  const Equipment(this.label);

  /// German display name.
  final String label;

  static Equipment? tryParse(String value) {
    for (final e in values) {
      if (e.name == value) return e;
    }
    return null;
  }
}
