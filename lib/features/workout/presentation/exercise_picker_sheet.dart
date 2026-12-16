import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/exercises/exercise_filter.dart';
import 'package:gym_tracker/features/exercises/application/exercise_providers.dart';
import 'package:gym_tracker/features/exercises/presentation/equipment_icon.dart';
import 'package:material_ui/material_ui.dart';

/// Bottom sheet to pick an exercise for the workout.
Future<Exercise?> showExercisePicker(
  BuildContext context, {
  Set<int> alreadyAdded = const {},
}) => showModalBottomSheet<Exercise>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => FractionallySizedBox(
    heightFactor: 0.9,
    child: _ExercisePicker(alreadyAdded: alreadyAdded),
  ),
);

class _ExercisePicker extends ConsumerStatefulWidget {
  const _ExercisePicker({required this.alreadyAdded});

  final Set<int> alreadyAdded;

  @override
  ConsumerState<_ExercisePicker> createState() => _ExercisePickerState();
}

class _ExercisePickerState extends ConsumerState<_ExercisePicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(allExercisesProvider).value ?? const [];
    final list = filterExercises(all, query: _query);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            key: const Key('exercisePickerSearch'),
            autofocus: true,
            onChanged: (v) => setState(() => _query = v),
            decoration: const InputDecoration(
              hintText: 'Übung suchen',
              prefixIcon: Icon(Icons.search),
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: list.length,
            itemExtent: 64,
            itemBuilder: (context, i) {
              final e = list[i];
              final added = widget.alreadyAdded.contains(e.id);
              return ListTile(
                leading: Icon(equipmentIcon(e.equipment)),
                title: Text(e.name),
                subtitle: Text(
                  e.primaryMuscles.map((m) => m.label).join(', '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: added ? const Icon(Icons.check) : null,
                enabled: !added,
                onTap: () => Navigator.pop(context, e),
              );
            },
          ),
        ),
      ],
    );
  }
}
