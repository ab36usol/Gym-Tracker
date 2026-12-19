import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/features/exercises/application/exercise_providers.dart';
import 'package:gym_tracker/features/exercises/presentation/equipment_icon.dart';
import 'package:material_ui/material_ui.dart';

/// Exercise library with search and muscle/equipment filters.
class ExercisesPage extends ConsumerWidget {
  const ExercisesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercises = ref.watch(filteredExercisesProvider);
    final includeArchived = ref.watch(
      exerciseFilterProvider.select((f) => f.includeArchived),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Übungen'),
        actions: [
          PopupMenuButton<void>(
            tooltip: 'Weitere Optionen',
            itemBuilder: (context) => [
              CheckedPopupMenuItem(
                checked: includeArchived,
                onTap: () => ref
                    .read(exerciseFilterProvider.notifier)
                    .setIncludeArchived(value: !includeArchived),
                child: const Text('Ausgeblendete anzeigen'),
              ),
            ],
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(112),
          child: _SearchAndFilters(),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        // All shell tabs live in one route: the default shared hero tag would
        // clash ("multiple heroes that share the same tag").
        heroTag: null,
        onPressed: () => context.go(AppRoutes.exerciseNew),
        icon: const Icon(Icons.add),
        label: const Text('Übung anlegen'),
      ),
      body: switch (exercises) {
        AsyncData(:final value) when value.isEmpty => const Center(
          child: Text('Keine Übungen gefunden'),
        ),
        AsyncData(:final value) => ListView.builder(
          padding: const EdgeInsets.only(bottom: 88),
          itemCount: value.length,
          itemExtent: 72,
          itemBuilder: (context, i) => _ExerciseTile(exercise: value[i]),
        ),
        AsyncError(:final error) => Center(child: Text('Fehler: $error')),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _SearchAndFilters extends ConsumerStatefulWidget {
  const _SearchAndFilters();

  @override
  ConsumerState<_SearchAndFilters> createState() => _SearchAndFiltersState();
}

class _SearchAndFiltersState extends ConsumerState<_SearchAndFilters> {
  late final TextEditingController _controller = TextEditingController(
    text: ref.read(exerciseFilterProvider).query,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(exerciseFilterProvider);
    final notifier = ref.read(exerciseFilterProvider.notifier);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Column(
        children: [
          TextField(
            controller: _controller,
            onChanged: notifier.setQuery,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Name, Muskel oder Gerät',
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              border: const OutlineInputBorder(),
              suffixIcon: filter.query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Suche löschen',
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _controller.clear();
                        notifier.setQuery('');
                      },
                    ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _FilterMenu<MuscleId>(
                  label: 'Muskel',
                  value: filter.muscle,
                  values: MuscleId.values,
                  labelOf: (m) => m.label,
                  onSelected: notifier.setMuscle,
                ),
                const SizedBox(width: 8),
                _FilterMenu<Equipment>(
                  label: 'Equipment',
                  value: filter.equipment,
                  values: Equipment.values,
                  labelOf: (e) => e.label,
                  onSelected: notifier.setEquipment,
                ),
                if (filter.hasFilters) ...[
                  const SizedBox(width: 8),
                  ActionChip(
                    avatar: const Icon(Icons.filter_alt_off, size: 18),
                    label: const Text('Zurücksetzen'),
                    onPressed: notifier.clearFilters,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Chip that opens a menu to pick one value (or "Alle").
class _FilterMenu<T> extends StatelessWidget {
  const _FilterMenu({
    required this.label,
    required this.value,
    required this.values,
    required this.labelOf,
    required this.onSelected,
    super.key,
  });

  final String label;
  final T? value;
  final List<T> values;
  final String Function(T) labelOf;
  final ValueChanged<T?> onSelected;

  @override
  Widget build(BuildContext context) {
    final current = value;
    return MenuAnchor(
      menuChildren: [
        MenuItemButton(
          onPressed: () => onSelected(null),
          child: Text('Alle (${label.toLowerCase()})'),
        ),
        for (final v in values)
          MenuItemButton(
            leadingIcon: v == current
                ? const Icon(Icons.check, size: 18)
                : const SizedBox(width: 18),
            onPressed: () => onSelected(v),
            child: Text(labelOf(v)),
          ),
      ],
      builder: (context, controller, _) => FilterChip(
        label: Text(current == null ? label : labelOf(current)),
        selected: current != null,
        onSelected: (_) =>
            controller.isOpen ? controller.close() : controller.open(),
        avatar: current == null ? const Icon(Icons.arrow_drop_down) : null,
      ),
    );
  }
}

class _ExerciseTile extends StatelessWidget {
  const _ExerciseTile({required this.exercise});

  final Exercise exercise;

  @override
  Widget build(BuildContext context) {
    final muscles = [
      ...exercise.primaryMuscles,
      ...exercise.secondaryMuscles,
    ].map((m) => m.label).join(', ');
    return ListTile(
      leading: CircleAvatar(child: Icon(equipmentIcon(exercise.equipment))),
      title: Text(exercise.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${exercise.equipment.label} · $muscles',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: exercise.isArchived
          ? const Icon(Icons.visibility_off_outlined)
          : exercise.isCustom
          ? const Chip(
              label: Text('Eigene'),
              visualDensity: VisualDensity.compact,
            )
          : null,
      onTap: () => context.go(AppRoutes.exerciseDetail(exercise.id)),
    );
  }
}
