import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/domain/calendar/calendar_logic.dart';
import 'package:gym_tracker/domain/calendar/calendar_models.dart';
import 'package:gym_tracker/domain/core/date_utils.dart';
import 'package:gym_tracker/domain/plans/plan_models.dart';
import 'package:gym_tracker/features/plans/application/plan_providers.dart';
import 'package:material_ui/material_ui.dart';

/// Default time for newly entered trainings (18:00).
const int kDefaultScheduleMinutes = 18 * 60;

/// Adds or edits a scheduled workout. Returns the edited values (id 0 for a
/// new entry) or null when cancelled. Saving is up to the caller.
Future<ScheduledWorkout?> showScheduleSheet(
  BuildContext context, {
  required DateTime day,
  ScheduledWorkout? existing,
}) => showModalBottomSheet<ScheduledWorkout>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: _ScheduleForm(
      initial:
          existing ??
          ScheduledWorkout(
            id: 0,
            date: dateOnly(day),
            timeOfDayMinutes: kDefaultScheduleMinutes,
          ),
      isNew: existing == null,
    ),
  ),
);

class _ScheduleForm extends ConsumerStatefulWidget {
  const _ScheduleForm({required this.initial, required this.isNew});

  final ScheduledWorkout initial;
  final bool isNew;

  @override
  ConsumerState<_ScheduleForm> createState() => _ScheduleFormState();
}

class _ScheduleFormState extends ConsumerState<_ScheduleForm> {
  late DateTime _date = widget.initial.date;
  late int? _time = widget.initial.timeOfDayMinutes;
  late int? _planDayId = widget.initial.planDayId;
  late final _note = TextEditingController(text: widget.initial.note ?? '');

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = dateOnly(picked));
  }

  Future<void> _pickTime() async {
    final m = _time ?? kDefaultScheduleMinutes;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
    );
    if (picked != null) {
      setState(() => _time = timeOfDayToMinutes(picked.hour, picked.minute));
    }
  }

  void _save() => Navigator.pop(
    context,
    widget.initial.copyWith(
      date: _date,
      timeOfDayMinutes: _time,
      planDayId: _planDayId,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plans = ref.watch(plansProvider).value ?? const <WorkoutPlan>[];
    final dayIds = {
      for (final p in plans)
        for (final d in p.days) d.id,
    };
    // A linked day may have been deleted meanwhile.
    final selectedDay = dayIds.contains(_planDayId) ? _planDayId : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.isNew ? 'Training eintragen' : 'Training bearbeiten',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          ListTile(
            key: const Key('scheduleDate'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event),
            title: Text(formatDate(_date)),
            subtitle: const Text('Datum'),
            onTap: _pickDate,
          ),
          ListTile(
            key: const Key('scheduleTime'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.schedule),
            title: Text(
              _time == null
                  ? 'Keine Uhrzeit'
                  : '${formatTimeOfDay(_time!)} Uhr',
            ),
            subtitle: const Text('Uhrzeit'),
            onTap: _pickTime,
            trailing: _time == null
                ? null
                : IconButton(
                    key: const Key('clearScheduleTime'),
                    tooltip: 'Uhrzeit entfernen',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => _time = null),
                  ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<int?>(
            key: const Key('schedulePlanDay'),
            initialValue: selectedDay,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Plan-Tag',
              border: OutlineInputBorder(),
            ),
            items: [
              const DropdownMenuItem(child: Text('Freies Training')),
              for (final p in plans)
                for (final d in p.days)
                  DropdownMenuItem(
                    value: d.id,
                    child: Text(
                      '${p.name} · ${d.name}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
            ],
            onChanged: (v) => setState(() => _planDayId = v),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('scheduleNote'),
            controller: _note,
            maxLength: 200,
            decoration: const InputDecoration(
              labelText: 'Notiz (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('saveSchedule'),
            onPressed: _save,
            child: const Text('Speichern'),
          ),
        ],
      ),
    );
  }
}
