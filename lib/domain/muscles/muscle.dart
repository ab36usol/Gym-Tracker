/// Which body view a muscle is visible on.
enum BodySide { front, back, both }

/// How strongly an exercise targets a muscle.
enum MuscleRole { primary, secondary }

/// The fixed list of muscle groups.
///
/// IMPORTANT: [name] is persisted in the database and used as the SVG path id
/// in `assets/muscles/*.svg`. Never rename an existing value – only add new
/// ones (with a DB migration that inserts the new row).
enum MuscleId {
  chest('Brust', BodySide.front),
  frontDelts('Vordere Schulter', BodySide.front),
  sideDelts('Seitliche Schulter', BodySide.both),
  rearDelts('Hintere Schulter', BodySide.back),
  biceps('Bizeps', BodySide.front),
  triceps('Trizeps', BodySide.back),
  forearms('Unterarme', BodySide.both),
  abs('Bauch', BodySide.front),
  obliques('Seitliche Bauchmuskeln', BodySide.front),
  traps('Oberer Rücken / Trapez', BodySide.both),
  lats('Latissimus', BodySide.back),
  lowerBack('Unterer Rücken', BodySide.back),
  glutes('Gesäß', BodySide.back),
  quads('Quadrizeps', BodySide.front),
  hamstrings('Beinbeuger', BodySide.back),
  calves('Waden', BodySide.both),
  adductors('Adduktoren', BodySide.front);

  const MuscleId(this.label, this.side);

  /// German display name.
  final String label;
  final BodySide side;

  /// Id of the `<path>` in the muscle SVGs.
  String get svgId => name;

  static MuscleId? tryParse(String value) {
    for (final m in values) {
      if (m.name == value) return m;
    }
    return null;
  }
}
