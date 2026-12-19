import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/calculations/progress.dart';
import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/exercises/exercise_filter.dart';
import 'package:gym_tracker/domain/muscles/muscle_groups.dart';
import 'package:gym_tracker/features/exercises/application/exercise_providers.dart';
import 'package:gym_tracker/features/exercises/presentation/equipment_icon.dart';
import 'package:gym_tracker/features/exercises/presentation/exercise_edit_page.dart';
import 'package:gym_tracker/features/progress/application/progress_providers.dart';
import 'package:material_ui/material_ui.dart';

/// Recently trained exercises offered before anything is typed.
const int kPickerRecentExercises = 5;

/// Bottom sheet to pick an exercise for the workout or a plan day: search
/// by name, muscle or equipment, filter chips, recently used exercises and
/// "create a new one".
Future<Exercise?> showExercisePicker(
  BuildContext context, {
  Set<int> alreadyAdded = const {},
}) => showModalBottomSheet<Exercise>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => FractionallySizedBox(
    heightFactor: 0.95,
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
  final _search = TextEditingController();
  String? _group;
  Equipment? _equipment;

  String get _query => _search.text.trim();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Creates a custom exercise (name prefilled) and picks it right away.
  Future<void> _create() async {
    final repo = ref.read(exerciseRepositoryProvider);
    final id = await Navigator.of(context, rootNavigator: true).push<int>(
      MaterialPageRoute(
        builder: (context) => ExerciseEditPage(
          initialName: _query,
          initialEquipment: _equipment,
          popWithId: true,
        ),
      ),
    );
    if (id == null) return;
    final created = await repo.getById(id);
    if (created != null && mounted) Navigator.pop(context, created);
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(allExercisesProvider).value ?? const <Exercise>[];
    final list = filterExercises(
      all,
      query: _query,
      group: _group,
      equipment: _equipment,
    );
    final unfiltered = _query.isEmpty && _group == null && _equipment == null;
    final recent = unfiltered ? _recent(list) : const <Exercise>[];

    final rows = <Widget Function()>[
      if (recent.isNotEmpty) ...[
        () => const _Header('Zuletzt benutzt'),
        for (final e in recent) () => _tile(e),
        () => const _Header('Alle Übungen'),
      ],
      if (list.isEmpty)
        () => const Padding(
          key: Key('pickerEmpty'),
          padding: EdgeInsets.fromLTRB(24, 24, 24, 8),
          child: Text(
            'Keine passende Übung gefunden. Suche nach Name, Muskel oder '
            'Gerät – oder lege sie einfach neu an.',
            textAlign: TextAlign.center,
          ),
        ),
      for (final e in list) () => _tile(e),
      () => ListTile(
        key: const Key('pickerCreate'),
        leading: const Icon(Icons.add_circle_outline),
        title: Text(
          _query.isEmpty
              ? 'Eigene Übung anlegen'
              : '„$_query“ als eigene Übung anlegen',
        ),
        onTap: () => unawaited(_create()),
      ),
    ];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            key: const Key('exercisePickerSearch'),
            controller: _search,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Name, Muskel oder Gerät',
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              border: const OutlineInputBorder(),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      key: const Key('pickerClear'),
                      tooltip: 'Suche löschen',
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(_search.clear),
                    ),
            ),
          ),
        ),
        _ChipRow(
          children: [
            for (final g in kMuscleGroups.keys)
              ChoiceChip(
                key: Key('pickerGroup_$g'),
                label: Text(g),
                selected: _group == g,
                onSelected: (on) => setState(() => _group = on ? g : null),
              ),
          ],
        ),
        _ChipRow(
          children: [
            for (final e in Equipment.values)
              ChoiceChip(
                key: Key('pickerEquipment_${e.name}'),
                avatar: Icon(equipmentIcon(e), size: 18),
                label: Text(e.label),
                showCheckmark: false,
                selected: _equipment == e,
                onSelected: (on) => setState(() => _equipment = on ? e : null),
              ),
          ],
        ),
        const Divider(height: 8),
        Expanded(
          child: ListView.builder(
            key: const Key('pickerList'),
            // The keyboard must not hide the last entries.
            padding: EdgeInsets.only(
              bottom: 16 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            itemCount: rows.length,
            itemBuilder: (context, i) => rows[i](),
          ),
        ),
      ],
    );
  }

  List<Exercise> _recent(List<Exercise> available) {
    final byId = {for (final e in available) e.id: e};
    return [
      for (final t
          in ref.watch(trainedExercisesProvider).value ??
              const <TrainedExercise>[])
        if (!widget.alreadyAdded.contains(t.exerciseId)) ?byId[t.exerciseId],
    ].take(kPickerRecentExercises).toList();
  }

  Widget _tile(Exercise e) {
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
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
    child: Text(
      text,
      style: Theme.of(context).textTheme.labelLarge
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );
}

/// One horizontally scrolling line of filter chips.
class _ChipRow extends StatelessWidget {
  const _ChipRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: children.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (_, i) => Center(child: children[i]),
    ),
  );
}
