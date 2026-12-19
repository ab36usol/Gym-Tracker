/// How a set felt (three smileys). Stored as RPE in `set_entries.rpe`, so
/// there is only ONE rating per set, no matter how it was entered.
enum SetEffort {
  easy('Leicht', 7),
  medium('Ging so', 8.5),
  hard('Kaum geschafft', 10);

  const SetEffort(this.label, this.rpe);

  final String label;

  /// RPE stored for this smiley.
  final double rpe;
}

/// Smiley of a stored RPE: up to 7.5 easy, from 9.5 hard.
SetEffort? effortOfRpe(double? rpe) => switch (rpe) {
  null => null,
  <= 7.5 => SetEffort.easy,
  < 9.5 => SetEffort.medium,
  _ => SetEffort.hard,
};
