import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/muscles/muscle_selection.dart';

void main() {
  test('tap cycle: none -> primary -> secondary -> none', () {
    expect(nextMuscleRoleOnTap(null), MuscleRole.primary);
    expect(nextMuscleRoleOnTap(MuscleRole.primary), MuscleRole.secondary);
    expect(nextMuscleRoleOnTap(MuscleRole.secondary), isNull);
  });

  test('toggleMuscle only changes the tapped muscle', () {
    var sel = <MuscleId, MuscleRole>{MuscleId.chest: MuscleRole.primary};
    sel = toggleMuscle(sel, MuscleId.triceps);
    expect(sel, {
      MuscleId.chest: MuscleRole.primary,
      MuscleId.triceps: MuscleRole.primary,
    });
    sel = toggleMuscle(sel, MuscleId.triceps);
    expect(sel[MuscleId.triceps], MuscleRole.secondary);
    sel = toggleMuscle(sel, MuscleId.triceps);
    expect(sel, {MuscleId.chest: MuscleRole.primary});
  });

  test('roleIntensities: primary = 1.0, secondary = 1/3', () {
    expect(
      roleIntensities({
        MuscleId.chest: MuscleRole.primary,
        MuscleId.triceps: MuscleRole.secondary,
      }),
      {MuscleId.chest: 1.0, MuscleId.triceps: kSecondaryMuscleIntensity},
    );
  });
}
