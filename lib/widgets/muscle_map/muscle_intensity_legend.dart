import 'package:gym_tracker/domain/calculations/muscle_heatmap.dart';
import 'package:gym_tracker/widgets/muscle_map/muscle_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Colour scale of the training heatmap: white (untrained) → light red
/// (1 exercise) → strong red (≥ [saturationPoints] exercises).
class MuscleIntensityLegend extends StatelessWidget {
  const MuscleIntensityLegend({
    this.saturationPoints = kDefaultHeatmapSaturationPoints,
    super.key,
  });

  final double saturationPoints;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall;
    final saturation = saturationPoints.round();
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Column(
        children: [
          const MuscleColorBar(),
          const SizedBox(height: 4),
          SizedBox(
            height: 16,
            child: Stack(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text('0', style: style),
                ),
                // 1 exercise (primary) = 1/saturation of the scale.
                Align(
                  alignment: Alignment(2 / saturationPoints - 1, 0),
                  child: Text('1 Übung', style: style),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text('≥ $saturation Übungen', style: style),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The heatmap colour scale as a bar (white → strong red).
class MuscleColorBar extends StatelessWidget {
  const MuscleColorBar({super.key});

  @override
  Widget build(BuildContext context) => Container(
    height: 10,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(5),
      border: Border.all(color: const Color(0xFF8C8C8C)),
      gradient: LinearGradient(
        colors: [for (var i = 0; i <= 6; i++) muscleIntensityColor(i / 6)],
      ),
    ),
  );
}
