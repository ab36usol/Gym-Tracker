import 'package:gym_tracker/domain/muscles/muscle_selection.dart';
import 'package:gym_tracker/widgets/muscle_map/muscle_colors.dart';
import 'package:material_ui/material_ui.dart';

/// "■ Primär  ■ Sekundär" legend for exercise muscle maps.
class MuscleRoleLegend extends StatelessWidget {
  const MuscleRoleLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    Widget item(Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: color,
            border: Border.all(color: const Color(0xFF8C8C8C)),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: style),
      ],
    );
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 16,
      runSpacing: 4,
      children: [
        item(muscleIntensityColor(1), 'Primär'),
        item(muscleIntensityColor(kSecondaryMuscleIntensity), 'Sekundär'),
      ],
    );
  }
}
