import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/core/utils/number_input.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/plans/plan_logic.dart';
import 'package:gym_tracker/domain/plans/plan_models.dart';
import 'package:gym_tracker/domain/workout/workout_logic.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';
import 'package:gym_tracker/features/workout/application/workout_providers.dart';
import 'package:material_ui/material_ui.dart';

/// One exercise of the running workout with its sets.
class WorkoutExerciseCard extends ConsumerWidget {
  const WorkoutExerciseCard({
    required this.sessionId,
    required this.group,
    required this.exercise,
    this.target,
    super.key,
  });

  final int sessionId;
  final SessionExerciseGroup group;
  final Exercise? exercise;

  /// Target from the plan day this workout was started from (if any).
  final PlanExercise? target;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final actions = ref.read(workoutActionsProvider);
    final last = ref
        .watch(lastPerformanceProvider(group.exerciseId, sessionId))
        .value;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    exercise?.name ?? 'Übung #${group.exerciseId}',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                Text(
                  '${group.completedSets}/${group.sets.length}',
                  style: theme.textTheme.labelLarge,
                ),
                PopupMenuButton<void>(
                  tooltip: 'Übungsoptionen',
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      onTap: () => unawaited(
                        actions.removeExercise(sessionId, group.exerciseId),
                      ),
                      child: const Text('Übung entfernen'),
                    ),
                  ],
                ),
              ],
            ),
            if (target case final t?)
              Padding(
                padding: const EdgeInsets.only(bottom: 2, right: 8),
                child: Text(
                  'Ziel: ${describeTarget(t, formatWeight: formatWeight)}',
                  key: Key('target_${group.exerciseId}'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            if (last != null && last.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 4, right: 8),
                child: Text(
                  'Letztes Mal: '
                  '${last.map((s) => formatSet(s.reps, s.weight)).join(' · ')}',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            const _SetHeader(),
            for (final (i, set) in group.sets.indexed)
              SetRow(
                key: ValueKey(set.id),
                set: set,
                label: set.isWarmup ? 'A' : '${_workingIndex(i) + 1}',
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: Key('addSet_${group.exerciseId}'),
                onPressed: () => unawaited(actions.addSet(sessionId, group)),
                icon: const Icon(Icons.add),
                label: const Text('Satz'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Working sets are numbered 1, 2, 3 …; warm-ups show "A".
  int _workingIndex(int index) =>
      group.sets.take(index).where((s) => !s.isWarmup).length;
}

class _SetHeader extends StatelessWidget {
  const _SetHeader();

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall;
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Row(
        children: [
          SizedBox(width: 44, child: Text('Satz', style: style)),
          Expanded(child: Text('kg', style: style)),
          const SizedBox(width: 8),
          Expanded(child: Text('Wdh.', style: style)),
          const SizedBox(width: 48),
        ],
      ),
    );
  }
}

/// One editable set. Values are written to the DB on every change.
class SetRow extends ConsumerStatefulWidget {
  const SetRow({required this.set, required this.label, super.key});

  final SetEntry set;
  final String label;

  @override
  ConsumerState<SetRow> createState() => _SetRowState();
}

class _SetRowState extends ConsumerState<SetRow> {
  late final TextEditingController _weight = TextEditingController(
    text: formatDecimalInput(widget.set.weight),
  );
  late final TextEditingController _reps = TextEditingController(
    text: '${widget.set.reps}',
  );
  final _weightFocus = FocusNode();
  final _repsFocus = FocusNode();

  @override
  void didUpdateWidget(SetRow old) {
    super.didUpdateWidget(old);
    // Sync from DB only when the user is not typing in that field.
    if (!_weightFocus.hasFocus &&
        parseDecimalInput(_weight.text) != widget.set.weight) {
      _weight.text = formatDecimalInput(widget.set.weight);
    }
    if (!_repsFocus.hasFocus && parseIntInput(_reps.text) != widget.set.reps) {
      _reps.text = '${widget.set.reps}';
    }
  }

  @override
  void dispose() {
    _weight.dispose();
    _reps.dispose();
    _weightFocus.dispose();
    _repsFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final set = widget.set;
    final actions = ref.read(workoutActionsProvider);
    final scheme = Theme.of(context).colorScheme;
    final done = set.isCompleted;

    return Dismissible(
      key: ValueKey('dismiss_${set.id}'),
      direction: DismissDirection.endToStart,
      background: ColoredBox(
        color: scheme.errorContainer,
        child: Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
          ),
        ),
      ),
      onDismissed: (_) => unawaited(actions.deleteSet(set.id)),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsets.only(right: 4),
        decoration: BoxDecoration(
          color: done ? scheme.primaryContainer.withValues(alpha: 0.6) : null,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 44,
              child: Tooltip(
                message: set.isWarmup
                    ? 'Aufwärmsatz – tippen für Arbeitssatz'
                    : 'Tippen für Aufwärmsatz',
                child: TextButton(
                  key: Key('warmup_${set.id}'),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(40, 40),
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: () => unawaited(actions.toggleWarmup(set)),
                  child: Text(widget.label),
                ),
              ),
            ),
            Expanded(
              child: _NumberField(
                key: Key('weight_${set.id}'),
                controller: _weight,
                focusNode: _weightFocus,
                decimal: true,
                onChanged: (text) {
                  final v = parseDecimalInput(text);
                  if (v != null && v != set.weight) {
                    unawaited(actions.updateValues(set.id, weight: v));
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _NumberField(
                key: Key('reps_${set.id}'),
                controller: _reps,
                focusNode: _repsFocus,
                decimal: false,
                onChanged: (text) {
                  final v = parseIntInput(text);
                  if (v != null && v != set.reps) {
                    unawaited(actions.updateValues(set.id, reps: v));
                  }
                },
              ),
            ),
            IconButton(
              key: Key('complete_${set.id}'),
              tooltip: done ? 'Satz wieder öffnen' : 'Satz abhaken',
              isSelected: done,
              icon: const Icon(Icons.check_circle_outline),
              selectedIcon: const Icon(Icons.check_circle),
              color: done ? scheme.primary : null,
              onPressed: () {
                FocusScope.of(context).unfocus();
                unawaited(actions.setCompleted(set, completed: !done));
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.controller,
    required this.focusNode,
    required this.decimal,
    required this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool decimal;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    focusNode: focusNode,
    onChanged: onChanged,
    textAlign: TextAlign.center,
    keyboardType: TextInputType.numberWithOptions(decimal: decimal),
    inputFormatters: [
      FilteringTextInputFormatter.allow(
        decimal ? RegExp(r'[0-9.,]') : RegExp('[0-9]'),
      ),
      LengthLimitingTextInputFormatter(decimal ? 6 : 3),
    ],
    onTap: () => controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: controller.text.length,
    ),
    decoration: const InputDecoration(
      isDense: true,
      contentPadding: EdgeInsets.symmetric(vertical: 10),
      border: OutlineInputBorder(),
    ),
  );
}
