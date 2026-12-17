import 'package:flutter/services.dart';
import 'package:gym_tracker/core/utils/number_input.dart';
import 'package:gym_tracker/domain/exercises/tracking.dart';
import 'package:gym_tracker/domain/plans/plan_models.dart';
import 'package:material_ui/material_ui.dart';

const List<int> _restPresets = [60, 90, 120, 180];

/// Edits the targets of a plan exercise. Returns the updated value or null.
Future<PlanExercise?> showPlanTargetSheet(
  BuildContext context, {
  required PlanExercise target,
  required String exerciseName,
  ExerciseTracking tracking = ExerciseTracking.weightReps,
}) => showModalBottomSheet<PlanExercise>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: _PlanTargetForm(
      target: target,
      exerciseName: exerciseName,
      tracking: tracking,
    ),
  ),
);

class _PlanTargetForm extends StatefulWidget {
  const _PlanTargetForm({
    required this.target,
    required this.exerciseName,
    required this.tracking,
  });

  final PlanExercise target;
  final String exerciseName;
  final ExerciseTracking tracking;

  @override
  State<_PlanTargetForm> createState() => _PlanTargetFormState();
}

class _PlanTargetFormState extends State<_PlanTargetForm> {
  late final _sets = TextEditingController(text: '${widget.target.targetSets}');
  late final _reps = TextEditingController(
    text: widget.target.targetReps?.toString() ?? '',
  );
  late final _weight = TextEditingController(
    text: widget.target.targetWeight == null
        ? ''
        : formatDecimalInput(widget.target.targetWeight!),
  );
  late final _rest = TextEditingController(
    text: '${widget.target.restSeconds}',
  );
  late final _duration = TextEditingController(
    text: widget.target.targetDurationSeconds == null
        ? ''
        : formatDurationInput(widget.target.targetDurationSeconds!),
  );

  bool get _timed => widget.tracking.isTimed;

  int? get _durationValue => parseDurationInput(
    _duration.text,
    plainUnit: plainDurationUnit(widget.tracking),
  );

  @override
  void dispose() {
    for (final c in [_sets, _reps, _weight, _rest, _duration]) {
      c.dispose();
    }
    super.dispose();
  }

  int? get _setsValue {
    final v = parseIntInput(_sets.text);
    return (v == null || v < 1 || v > 20) ? null : v;
  }

  int? get _restValue {
    final v = parseIntInput(_rest.text);
    return (v == null || v > 1800) ? null : v;
  }

  bool get _valid =>
      _setsValue != null &&
      _restValue != null &&
      (_reps.text.trim().isEmpty || parseIntInput(_reps.text) != null) &&
      (_weight.text.trim().isEmpty ||
          parseDecimalInput(_weight.text) != null) &&
      (_duration.text.trim().isEmpty || (_durationValue ?? 0) > 0);

  void _save() {
    if (!_valid) return;
    final reps = parseIntInput(_reps.text);
    Navigator.pop(
      context,
      widget.target.copyWith(
        targetSets: _setsValue!,
        targetReps: (reps == null || reps == 0) ? null : reps,
        targetWeight: parseDecimalInput(_weight.text),
        restSeconds: _restValue!,
        targetDurationSeconds: _timed ? _durationValue : null,
      ),
    );
  }

  Widget _field(
    String key,
    TextEditingController c,
    String label, {
    String? hint,
    bool decimal = false,
    bool time = false,
  }) => TextField(
    key: Key(key),
    controller: c,
    onChanged: (_) => setState(() {}),
    keyboardType: time
        ? TextInputType.datetime
        : TextInputType.numberWithOptions(decimal: decimal),
    inputFormatters: [
      FilteringTextInputFormatter.allow(
        time
            ? RegExp('[0-9:]')
            : decimal
            ? RegExp(r'[0-9.,]')
            : RegExp('[0-9]'),
      ),
    ],
    decoration: InputDecoration(
      labelText: label,
      helperText: hint,
      border: const OutlineInputBorder(),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rest = _restValue;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.exerciseName, style: theme.textTheme.titleLarge),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _field('targetSets', _sets, 'Sätze')),
              const SizedBox(width: 12),
              Expanded(
                child: _timed
                    ? _field(
                        'targetDuration',
                        _duration,
                        widget.tracking == ExerciseTracking.cardio
                            ? 'Dauer (min)'
                            : 'Dauer (s)',
                        hint: 'z. B. 1:30, leer = wie zuletzt',
                        time: true,
                      )
                    : _field(
                        'targetReps',
                        _reps,
                        'Wdh.',
                        hint: 'leer = wie zuletzt',
                      ),
              ),
            ],
          ),
          if (!_timed) ...[
            const SizedBox(height: 12),
            _field(
              'targetWeight',
              _weight,
              'Gewicht (kg)',
              hint: 'leer = Gewicht vom letzten Mal',
              decimal: true,
            ),
          ],
          const SizedBox(height: 16),
          Text('Pause', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final p in _restPresets)
                ChoiceChip(
                  label: Text(
                    '${p ~/ 60}:${(p % 60).toString().padLeft(2, '0')}',
                  ),
                  selected: rest == p,
                  onSelected: (_) => setState(() => _rest.text = '$p'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          _field('targetRest', _rest, 'Pause in Sekunden'),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('saveTargets'),
            onPressed: _valid ? _save : null,
            child: const Text('Übernehmen'),
          ),
        ],
      ),
    );
  }
}
