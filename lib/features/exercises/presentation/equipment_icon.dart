import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:material_ui/material_ui.dart';

IconData equipmentIcon(Equipment equipment) => switch (equipment) {
  Equipment.barbell => Icons.fitness_center,
  Equipment.ezBar => Icons.fitness_center,
  Equipment.dumbbell => Icons.sports_gymnastics,
  Equipment.kettlebell => Icons.sports_handball,
  Equipment.machine => Icons.precision_manufacturing_outlined,
  Equipment.cable => Icons.cable,
  Equipment.bodyweight => Icons.accessibility_new,
  Equipment.band => Icons.linear_scale,
  Equipment.other => Icons.category_outlined,
};
