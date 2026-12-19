import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker/core/utils/clock.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/core/utils/number_input.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/exercises/tracking.dart';
import 'package:gym_tracker/domain/plans/plan_logic.dart';
import 'package:gym_tracker/domain/plans/plan_models.dart';
import 'package:gym_tracker/domain/settings/preferences.dart';
import 'package:gym_tracker/domain/stats/enjoyer.dart' show enjoyerExerciseName;
import 'package:gym_tracker/domain/training/effort.dart';
import 'package:gym_tracker/domain/training/training_aids.dart';
import 'package:gym_tracker/domain/workout/trained_side.dart';
import 'package:gym_tracker/domain/workout/workout_logic.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';
import 'package:gym_tracker/features/workout/application/workout_providers.dart';
import 'package:gym_tracker/features/workout/presentation/set_effort_row.dart';
import 'package:gym_tracker/features/workout/presentation/training_aid_sheets.dart';
import 'package:material_ui/material_ui.dart';

/// One exercise of the running workout with its sets.
class WorkoutExerciseCard extends ConsumerWidget {
  const WorkoutExerciseCard({
    required this.sessionId,
    required this.group,
    required this.exercise,
    this.target,
    this.opposite,
    this.onAddOpposite,
    super.key,
  });

  final int sessionId;
  final SessionExerciseGroup group;
  final Exercise? exercise;

  /// Target from the plan day this workout was started from (if any).
  final PlanExercise? target;

  /// The other direction of the same machine, if it can be added.
  final Exercise? opposite;
  final VoidCallback? onAddOpposite;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final actions = ref.read(workoutActionsProvider);
    final last = ref
        .watch(lastPerformanceProvider(group.exerciseId, sessionId))
        .value;
    final prefs =
        ref.watch(preferencesProvider).value ?? const UserPreferences();
    final equipment = exercise?.equipment ?? Equipment.other;
    final tracking = exercise?.tracking ?? ExerciseTracking.weightReps;
    final timed = tracking.isTimed;
    final weighted = !timed && weightStepFor(equipment) > 0;
    final usesBar =
        !timed &&
        (equipment == Equipment.barbell || equipment == Equipment.ezBar);
    final openWorking = [
      for (final s in group.sets)
        if (!s.isCompleted && !s.isWarmup) s,
    ];
    // One-sided and normal sets use different weights: only compare like
    // with like.
    final oneSided = openWorking.any((s) => s.side != null);
    final suggestion = last == null || last.isEmpty || timed
        ? null
        : suggestProgression(
            lastSets: setsOfKind(last, oneSided: oneSided),
            equipment: equipment,
            targetReps: target?.targetReps,
            useEffort: prefs.setEffort,
            previousSets: !prefs.setEffort
                ? const []
                : setsOfKind(
                    ref
                            .watch(
                              performanceBeforeProvider(
                                group.exerciseId,
                                last.first.sessionId,
                              ),
                            )
                            .value ??
                        const [],
                    oneSided: oneSided,
                  ),
          );
    final showSide = prefs.oneSided && group.sets.any((s) => s.side != null);
    final latestDone = group.sets
        .where((s) => s.isWorkingSet)
        .fold<SetEntry?>(
          null,
          (a, b) =>
              a == null || !b.completedAt!.isBefore(a.completedAt!) ? b : a,
        );
    SetRowOptions optionsOf(SetEntry s) => SetRowOptions(
      effortIcons: prefs.setEffort,
      // Rated sets collapse, except the latest one (easy to correct).
      askEffort:
          prefs.setEffort &&
          s.isWorkingSet &&
          (s.rpe == null || s.id == latestDone?.id),
      showSide: showSide,
    );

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
                PopupMenuButton<_ExerciseAction>(
                  key: Key('exerciseMenu_${group.exerciseId}'),
                  tooltip: 'Übungsoptionen',
                  onSelected: (a) =>
                      unawaited(_onMenu(context, ref, a, suggestion)),
                  itemBuilder: (context) => [
                    if (weighted)
                      const PopupMenuItem(
                        value: _ExerciseAction.warmup,
                        child: ListTile(
                          leading: Icon(Icons.whatshot_outlined),
                          title: Text('Aufwärmsätze'),
                        ),
                      ),
                    if (usesBar)
                      const PopupMenuItem(
                        value: _ExerciseAction.plates,
                        child: ListTile(
                          leading: Icon(Icons.calculate_outlined),
                          title: Text('Scheibenrechner'),
                        ),
                      ),
                    if (prefs.oneSided)
                      const PopupMenuItem(
                        value: _ExerciseAction.side,
                        child: ListTile(
                          leading: Icon(Icons.back_hand_outlined),
                          title: Text('Einseitig (L/R)'),
                        ),
                      ),
                    const PopupMenuItem(
                      value: _ExerciseAction.remove,
                      child: ListTile(
                        leading: Icon(Icons.delete_outline),
                        title: Text('Übung entfernen'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (target case final t?)
              Padding(
                padding: const EdgeInsets.only(bottom: 2, right: 8),
                child: Text(
                  'Ziel: ${describeTarget(t, formatWeight: formatWeight, tracking: tracking)}',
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
                  '${last.map(formatSetEntry).join(' · ')}',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            if (suggestion != null && openWorking.isNotEmpty)
              _SuggestionLine(
                exerciseId: group.exerciseId,
                suggestion: suggestion,
                applied: openWorking.every(
                  (s) =>
                      s.weight == suggestion.weight &&
                      s.reps == suggestion.reps,
                ),
                onApply: () =>
                    unawaited(actions.applySuggestion(group, suggestion)),
              ),
            _SetHeader(tracking: tracking, showSide: showSide),
            for (final (i, set) in group.sets.indexed)
              if (timed)
                TimedSetRow(
                  key: ValueKey(set.id),
                  set: set,
                  tracking: tracking,
                  options: optionsOf(set),
                  label: set.isWarmup ? 'A' : '${_workingIndex(i) + 1}',
                )
              else
                SetRow(
                  key: ValueKey(set.id),
                  set: set,
                  options: optionsOf(set),
                  label: set.isWarmup ? 'A' : '${_workingIndex(i) + 1}',
                ),
            Row(
              children: [
                TextButton.icon(
                  key: Key('addSet_${group.exerciseId}'),
                  onPressed: () => unawaited(actions.addSet(sessionId, group)),
                  icon: const Icon(Icons.add),
                  label: const Text('Satz'),
                ),
                if (opposite case final other?)
                  Flexible(
                    child: TextButton.icon(
                      key: Key('opposite_${group.exerciseId}'),
                      onPressed: onAddOpposite,
                      icon: const Icon(Icons.swap_horiz),
                      label: Text(
                        'Gegenrichtung: ${enjoyerExerciseName(other.name)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Weight the warm-up / plate calculator start from: first open working
  /// set, else the suggestion, else the heaviest set of today.
  double _workingWeight(ProgressionSuggestion? suggestion) {
    for (final s in group.sets) {
      if (!s.isCompleted && !s.isWarmup && s.weight > 0) return s.weight;
    }
    if (suggestion != null && suggestion.weight > 0) return suggestion.weight;
    return group.sets.fold(0, (m, s) => s.weight > m ? s.weight : m);
  }

  Future<void> _onMenu(
    BuildContext context,
    WidgetRef ref,
    _ExerciseAction action,
    ProgressionSuggestion? suggestion,
  ) async {
    final actions = ref.read(workoutActionsProvider);
    final equipment = exercise?.equipment ?? Equipment.other;
    switch (action) {
      case _ExerciseAction.remove:
        await actions.removeExercise(sessionId, group.exerciseId);
      case _ExerciseAction.side:
        final choice = await showSideSheet(
          context,
          current: group.sets.lastOrNull?.side,
        );
        if (choice != null) {
          await actions.setExerciseSide(
            sessionId,
            group.exerciseId,
            choice.side,
          );
        }
      case _ExerciseAction.warmup:
        final weight = _workingWeight(suggestion);
        final sets = await showWarmupSheet(
          context,
          exerciseName: exercise?.name ?? 'Übung',
          workingWeight: weight,
          equipment: equipment,
        );
        if (sets != null) await actions.addWarmupSets(sessionId, group, sets);
      case _ExerciseAction.plates:
        final weight = _workingWeight(suggestion);
        await showPlateCalculator(
          context,
          initialWeight: weight > 0 ? weight : defaultBarWeight(equipment),
          equipment: equipment,
        );
    }
  }

  /// Working sets are numbered 1, 2, 3 …; warm-ups show "A".
  int _workingIndex(int index) =>
      group.sets.take(index).where((s) => !s.isWarmup).length;
}

enum _ExerciseAction { warmup, plates, side, remove }

/// Optional parts of a set row (switched on/off in the settings).
class SetRowOptions {
  const SetRowOptions({
    this.effortIcons = false,
    this.askEffort = false,
    this.showSide = false,
  });

  /// Show the rating as a smiley instead of "@8".
  final bool effortIcons;

  /// Show the three smileys below the set.
  final bool askEffort;

  /// Show the L / R button.
  final bool showSide;
}

/// Width of the L / R button.
const double _kSideWidth = 44;

/// "Vorschlag: 8 × 82,5 kg" with the reason and "Übernehmen".
class _SuggestionLine extends StatelessWidget {
  const _SuggestionLine({
    required this.exerciseId,
    required this.suggestion,
    required this.applied,
    required this.onApply,
  });

  final int exerciseId;
  final ProgressionSuggestion suggestion;

  /// All open working sets already hold the suggested values.
  final bool applied;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = suggestion;
    final reason = switch (s.kind) {
      ProgressionKind.increaseWeight =>
        'letztes Mal alle Wdh. geschafft: mehr Gewicht',
      ProgressionKind.keepWeight =>
        'letztes Mal geschafft, aber es war fordernd',
      ProgressionKind.decreaseWeight =>
        'letztes Mal deutlich zu schwer: etwas weniger Gewicht',
      ProgressionKind.moreReps when s.weight <= 0 =>
        'eine Wiederholung mehr als letztes Mal',
      ProgressionKind.moreReps =>
        'gleiches Gewicht, alle Sätze mit ${s.reps} Wdh. schaffen',
    };
    return Padding(
      key: Key('suggestion_$exerciseId'),
      padding: const EdgeInsets.only(bottom: 4, right: 8),
      child: Row(
        children: [
          Icon(Icons.trending_up, size: 18, color: theme.colorScheme.tertiary),
          const SizedBox(width: 6),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Vorschlag: ${formatSet(s.reps, s.weight)}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextSpan(text: ' · $reason'),
                ],
              ),
              style: theme.textTheme.bodySmall,
            ),
          ),
          if (!applied)
            TextButton(
              key: Key('applySuggestion_$exerciseId'),
              onPressed: onApply,
              child: const Text('Übernehmen'),
            ),
        ],
      ),
    );
  }
}

class _SetHeader extends StatelessWidget {
  const _SetHeader({required this.tracking, required this.showSide});

  final ExerciseTracking tracking;
  final bool showSide;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall;
    final (first, second) = switch (tracking) {
      ExerciseTracking.weightReps => ('kg', 'Wdh.'),
      ExerciseTracking.duration => ('Dauer (min:s)', null),
      ExerciseTracking.cardio => ('Dauer (min:s)', 'km'),
    };
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Row(
        children: [
          SizedBox(width: 44, child: Text('Satz', style: style)),
          if (showSide)
            SizedBox(
              width: _kSideWidth,
              child: Text('Seite', style: style),
            ),
          Expanded(
            flex: tracking.isTimed ? 3 : 1,
            child: Text(first, style: style),
          ),
          if (second != null) ...[
            const SizedBox(width: 8),
            Expanded(
              flex: tracking.isTimed ? 2 : 1,
              child: Text(second, style: style),
            ),
          ],
          const SizedBox(width: 48),
        ],
      ),
    );
  }
}

/// One editable weight × reps set. Values are written to the DB on every
/// change.
class SetRow extends ConsumerStatefulWidget {
  const SetRow({
    required this.set,
    required this.label,
    this.options = const SetRowOptions(),
    super.key,
  });

  final SetEntry set;
  final SetRowOptions options;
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
    return _SetRowFrame(
      set: set,
      label: widget.label,
      options: widget.options,
      fields: [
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
      ],
    );
  }
}

/// One editable timed set (plank, cardio): duration with a stopwatch and,
/// for cardio, the distance in km.
class TimedSetRow extends ConsumerStatefulWidget {
  const TimedSetRow({
    required this.set,
    required this.tracking,
    required this.label,
    this.options = const SetRowOptions(),
    super.key,
  });

  final SetEntry set;
  final SetRowOptions options;
  final ExerciseTracking tracking;
  final String label;

  @override
  ConsumerState<TimedSetRow> createState() => _TimedSetRowState();
}

class _TimedSetRowState extends ConsumerState<TimedSetRow> {
  late final TextEditingController _duration = TextEditingController(
    text: formatDurationInput(widget.set.durationSeconds ?? 0),
  );
  late final TextEditingController _distance = TextEditingController(
    text: _distanceText(widget.set.distanceMeters),
  );
  final _durationFocus = FocusNode();
  final _distanceFocus = FocusNode();

  static String _distanceText(int? meters) =>
      meters == null ? '' : formatDistanceInput(meters);

  int? _parseDuration(String text) =>
      parseDurationInput(text, plainUnit: plainDurationUnit(widget.tracking));

  @override
  void initState() {
    super.initState();
    // Leaving a field shows how the input was understood ("30" -> "30:00").
    _durationFocus.addListener(() {
      if (_durationFocus.hasFocus) return;
      final seconds = _parseDuration(_duration.text);
      _duration.text = formatDurationInput(
        seconds ?? widget.set.durationSeconds ?? 0,
      );
    });
    _distanceFocus.addListener(() {
      if (_distanceFocus.hasFocus) return;
      final text = _distance.text;
      _distance.text = text.trim().isEmpty
          ? ''
          : _distanceText(
              parseDistanceInput(text) ?? widget.set.distanceMeters,
            );
    });
  }

  @override
  void didUpdateWidget(TimedSetRow old) {
    super.didUpdateWidget(old);
    final set = widget.set;
    if (!_durationFocus.hasFocus &&
        _parseDuration(_duration.text) != set.durationSeconds) {
      _duration.text = formatDurationInput(set.durationSeconds ?? 0);
    }
    if (!_distanceFocus.hasFocus &&
        parseDistanceInput(_distance.text) != set.distanceMeters) {
      _distance.text = _distanceText(set.distanceMeters);
    }
  }

  @override
  void dispose() {
    _duration.dispose();
    _distance.dispose();
    _durationFocus.dispose();
    _distanceFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final set = widget.set;
    final actions = ref.read(workoutActionsProvider);
    final stopwatch = ref.watch(setStopwatchControllerProvider);
    final running = stopwatch?.setId == set.id;
    final now = running
        ? ref.watch(clockTickProvider).value ?? ref.read(clockProvider).now()
        : null;
    final scheme = Theme.of(context).colorScheme;

    return _SetRowFrame(
      set: set,
      label: widget.label,
      options: widget.options,
      // While the stopwatch runs, ticking the set stops it (and saves).
      onCheck: running ? () => unawaited(actions.stopStopwatch(set)) : null,
      fields: [
        Expanded(
          flex: 3,
          child: running
              ? _StopwatchDisplay(
                  key: Key('stopwatch_${set.id}'),
                  text: formatDurationInput(stopwatch!.elapsedSeconds(now!)),
                  onStop: () => unawaited(actions.stopStopwatch(set)),
                )
              : Row(
                  children: [
                    Expanded(
                      child: _TextInputField(
                        key: Key('duration_${set.id}'),
                        controller: _duration,
                        focusNode: _durationFocus,
                        allowed: RegExp('[0-9:]'),
                        maxLength: 8,
                        hint: widget.tracking == ExerciseTracking.cardio
                            ? 'min'
                            : 's',
                        onChanged: (text) {
                          final v = _parseDuration(text);
                          if (v != null && v != set.durationSeconds) {
                            unawaited(actions.updateDuration(set.id, v));
                          }
                        },
                      ),
                    ),
                    if (!set.isCompleted)
                      IconButton(
                        key: Key('startStopwatch_${set.id}'),
                        tooltip: 'Stoppuhr starten',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(Icons.timer_outlined, color: scheme.primary),
                        onPressed: () {
                          FocusScope.of(context).unfocus();
                          actions.startStopwatch(set);
                        },
                      ),
                  ],
                ),
        ),
        if (widget.tracking.hasDistance) ...[
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: _TextInputField(
              key: Key('distance_${set.id}'),
              controller: _distance,
              focusNode: _distanceFocus,
              allowed: RegExp(r'[0-9.,]'),
              maxLength: 6,
              hint: '–',
              onChanged: (text) {
                final v = parseDistanceInput(text);
                if (text.trim().isEmpty || v != null) {
                  if (v != set.distanceMeters) {
                    unawaited(actions.updateDistance(set.id, v));
                  }
                }
              },
            ),
          ),
        ],
      ],
    );
  }
}

/// Running stopwatch inside a set: live time + stop button.
class _StopwatchDisplay extends StatelessWidget {
  const _StopwatchDisplay({
    required this.text,
    required this.onStop,
    super.key,
  });

  final String text;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      height: 40,
      padding: const EdgeInsets.only(left: 12),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          Icon(Icons.timer, size: 18, color: scheme.onTertiaryContainer),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.titleMedium?.copyWith(
                color: scheme.onTertiaryContainer,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          IconButton(
            key: const Key('stopStopwatch'),
            tooltip: 'Stoppen und Satz abhaken',
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.stop_circle, color: scheme.onTertiaryContainer),
            onPressed: onStop,
          ),
        ],
      ),
    );
  }
}

/// Shared frame of a set row: swipe to delete, set label (tap: warm-up,
/// long press: RPE), the value [fields] and the tick button.
class _SetRowFrame extends ConsumerWidget {
  const _SetRowFrame({
    required this.set,
    required this.label,
    required this.fields,
    required this.options,
    this.onCheck,
  });

  final SetEntry set;
  final SetRowOptions options;
  final String label;
  final List<Widget> fields;

  /// Replaces the default tick action (e.g. stop a running stopwatch).
  final VoidCallback? onCheck;

  Future<void> _editRpe(BuildContext context, WidgetRef ref) async {
    final rpe = await showRpeSheet(context, setLabel: label, current: set.rpe);
    if (rpe == null) return;
    await ref.read(workoutActionsProvider).setRpe(set.id, rpe < 0 ? null : rpe);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.read(workoutActionsProvider);
    final scheme = Theme.of(context).colorScheme;
    final done = set.isCompleted;
    final effort = effortOfRpe(set.rpe);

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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 44,
                  child: Tooltip(
                    message: set.isWarmup
                        ? 'Aufwärmsatz – tippen für Arbeitssatz, '
                              'lange drücken für RPE'
                        : 'Tippen für Aufwärmsatz, lange drücken für RPE',
                    child: TextButton(
                      key: Key('warmup_${set.id}'),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(40, 40),
                        padding: EdgeInsets.zero,
                      ),
                      onPressed: () => unawaited(actions.toggleWarmup(set)),
                      onLongPress: () => unawaited(_editRpe(context, ref)),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(label),
                          if (effort != null && options.effortIcons)
                            Icon(
                              effortLook(effort).$1,
                              key: Key('effortIcon_${set.id}'),
                              size: 16,
                              color: effortLook(effort).$2,
                              semanticLabel: effort.label,
                            )
                          else if (set.rpe case final rpe?)
                            Text(
                              '@${formatRpe(rpe)}',
                              key: Key('rpeLabel_${set.id}'),
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (options.showSide)
                  SizedBox(
                    width: _kSideWidth,
                    child: Tooltip(
                      message: set.side?.label ?? 'Beide Seiten',
                      child: TextButton(
                        key: Key('side_${set.id}'),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(40, 40),
                          padding: EdgeInsets.zero,
                        ),
                        onPressed: () => unawaited(
                          actions.setSide(set.id, nextSide(set.side)),
                        ),
                        child: Text(set.side?.short ?? 'L+R'),
                      ),
                    ),
                  ),
                ...fields,
                IconButton(
                  key: Key('complete_${set.id}'),
                  tooltip: done ? 'Satz wieder öffnen' : 'Satz abhaken',
                  isSelected: done,
                  icon: const Icon(Icons.check_circle_outline),
                  selectedIcon: const Icon(Icons.check_circle),
                  color: done ? scheme.primary : null,
                  onPressed: () {
                    FocusScope.of(context).unfocus();
                    if (onCheck case final check?) {
                      check();
                    } else {
                      unawaited(actions.setCompleted(set, completed: !done));
                    }
                  },
                ),
              ],
            ),
            if (options.askEffort)
              SetEffortRow(
                setId: set.id,
                selected: effort,
                onSelected: (e) => unawaited(actions.setRpe(set.id, e?.rpe)),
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

/// Free text input (duration "1:30", distance "5,2").
class _TextInputField extends StatelessWidget {
  const _TextInputField({
    required this.controller,
    required this.focusNode,
    required this.allowed,
    required this.maxLength,
    required this.onChanged,
    this.hint,
    super.key,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final RegExp allowed;
  final int maxLength;
  final ValueChanged<String> onChanged;
  final String? hint;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    focusNode: focusNode,
    onChanged: onChanged,
    textAlign: TextAlign.center,
    // The number pad of many keyboards has no ":" – use the full keyboard.
    keyboardType: TextInputType.datetime,
    inputFormatters: [
      FilteringTextInputFormatter.allow(allowed),
      LengthLimitingTextInputFormatter(maxLength),
    ],
    onTap: () => controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: controller.text.length,
    ),
    decoration: InputDecoration(
      isDense: true,
      hintText: hint,
      contentPadding: const EdgeInsets.symmetric(vertical: 10),
      border: const OutlineInputBorder(),
    ),
  );
}
