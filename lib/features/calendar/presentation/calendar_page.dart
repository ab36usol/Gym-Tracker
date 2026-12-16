import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/constants/layout.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/core/utils/clock.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/calendar/calendar_logic.dart';
import 'package:gym_tracker/domain/calendar/calendar_models.dart';
import 'package:gym_tracker/domain/core/date_utils.dart';
import 'package:gym_tracker/features/calendar/application/calendar_providers.dart';
import 'package:gym_tracker/features/calendar/presentation/schedule_sheet.dart';
import 'package:gym_tracker/features/plans/presentation/start_plan_day.dart';
import 'package:gym_tracker/features/workout/application/workout_providers.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:table_calendar/table_calendar.dart' hide isSameDay;

/// Month/week calendar with performed workouts (dots) and planned trainings.
class CalendarPage extends ConsumerStatefulWidget {
  const CalendarPage({super.key});

  @override
  ConsumerState<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends ConsumerState<CalendarPage> {
  late DateTime _focused = _today;
  late DateTime _selected = _today;
  CalendarFormat _format = CalendarFormat.month;

  DateTime get _today => dateOnly(ref.read(clockProvider).now());

  /// table_calendar works with UTC dates; the app uses local midnight.
  static DateTime _local(DateTime d) => DateTime(d.year, d.month, d.day);

  void _goToday() => setState(() => _focused = _selected = _today);

  void _step(int direction) => setState(() {
    _focused = _format == CalendarFormat.month
        ? DateTime(_focused.year, _focused.month + direction)
        : DateTime(_focused.year, _focused.month, _focused.day + 7 * direction);
  });

  Future<void> _addScheduled() async {
    final result = await showScheduleSheet(context, day: _selected);
    if (result == null) return;
    await ref
        .read(scheduleRepositoryProvider)
        .add(
          date: result.date,
          timeOfDayMinutes: result.timeOfDayMinutes,
          planDayId: result.planDayId,
          note: result.note,
        );
    if (mounted) {
      setState(() => _focused = _selected = result.date);
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = _today;
    final range = calendarGridRange(_focused);
    final events =
        ref.watch(calendarEventsProvider(range.from, range.to)).value ??
        const <DateTime, DayEvents>{};

    final calendar = _CalendarCard(
      focused: _focused,
      selected: _selected,
      today: today,
      format: _format,
      events: events,
      onStep: _step,
      onFormatChanged: (f) => setState(() => _format = f),
      onDaySelected: (day) => setState(() => _focused = _selected = day),
      onPageChanged: (day) => setState(() => _focused = day),
      toLocal: _local,
    );
    final agenda = _DayAgenda(
      day: _selected,
      today: today,
      events: events[_selected] ?? const DayEvents(),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kalender'),
        actions: [
          IconButton(
            key: const Key('calendarToday'),
            tooltip: 'Heute',
            icon: const Icon(Icons.today),
            onPressed: _goToday,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('addScheduled'),
        onPressed: () => unawaited(_addScheduled()),
        icon: const Icon(Icons.add),
        label: const Text('Eintragen'),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= Breakpoints.expanded) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 440,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(8),
                    child: calendar,
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(8, 8, 8, 88),
                        sliver: agenda,
                      ),
                    ],
                  ),
                ),
              ],
            );
          }
          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                sliver: SliverToBoxAdapter(child: calendar),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 88),
                sliver: agenda,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CalendarCard extends StatelessWidget {
  const _CalendarCard({
    required this.focused,
    required this.selected,
    required this.today,
    required this.format,
    required this.events,
    required this.onStep,
    required this.onFormatChanged,
    required this.onDaySelected,
    required this.onPageChanged,
    required this.toLocal,
  });

  final DateTime focused;
  final DateTime selected;
  final DateTime today;
  final CalendarFormat format;
  final Map<DateTime, DayEvents> events;
  final void Function(int direction) onStep;
  final ValueChanged<CalendarFormat> onFormatChanged;
  final ValueChanged<DateTime> onDaySelected;
  final ValueChanged<DateTime> onPageChanged;
  final DateTime Function(DateTime) toLocal;

  List<CalendarMarker> _markers(DateTime utcDay) {
    final e = events[toLocal(utcDay)];
    return e == null ? const [] : dayMarkers(e, today: today);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dayText = theme.textTheme.bodyMedium!;

    // Only header-less TableCalendar is used: its header relies on the
    // legacy flutter/material widgets, the app uses material_ui.
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  key: const Key('calendarPrev'),
                  tooltip: 'Zurück',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => onStep(-1),
                ),
                Expanded(
                  child: Text(
                    DateFormat.yMMMM('de_DE').format(focused),
                    key: const Key('calendarTitle'),
                    style: theme.textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                ),
                IconButton(
                  key: const Key('calendarNext'),
                  tooltip: 'Weiter',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => onStep(1),
                ),
                const SizedBox(width: 4),
                SegmentedButton<CalendarFormat>(
                  key: const Key('calendarFormat'),
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  segments: const [
                    ButtonSegment(
                      value: CalendarFormat.month,
                      label: Text('Monat'),
                    ),
                    ButtonSegment(
                      value: CalendarFormat.week,
                      label: Text('Woche'),
                    ),
                  ],
                  selected: {format},
                  onSelectionChanged: (s) => onFormatChanged(s.single),
                ),
                const SizedBox(width: 4),
              ],
            ),
            TableCalendar<CalendarMarker>(
              locale: 'de_DE',
              firstDay: DateTime.utc(2000),
              lastDay: DateTime.utc(2100, 12, 31),
              focusedDay: focused,
              currentDay: today,
              calendarFormat: format,
              availableCalendarFormats: const {
                CalendarFormat.month: 'Monat',
                CalendarFormat.week: 'Woche',
              },
              startingDayOfWeek: StartingDayOfWeek.monday,
              headerVisible: false,
              rowHeight: 52,
              daysOfWeekHeight: 24,
              availableGestures: AvailableGestures.horizontalSwipe,
              selectedDayPredicate: (d) => isSameDay(toLocal(d), selected),
              eventLoader: _markers,
              onDaySelected: (day, _) => onDaySelected(toLocal(day)),
              onPageChanged: (day) => onPageChanged(toLocal(day)),
              onFormatChanged: onFormatChanged,
              daysOfWeekStyle: DaysOfWeekStyle(
                weekdayStyle: theme.textTheme.labelMedium!,
                weekendStyle: theme.textTheme.labelMedium!.copyWith(
                  color: scheme.primary,
                ),
              ),
              calendarStyle: CalendarStyle(
                // Room below the day circle for the marker dots.
                cellMargin: const EdgeInsets.fromLTRB(8, 2, 8, 12),
                defaultTextStyle: dayText,
                weekendTextStyle: dayText,
                outsideTextStyle: dayText.copyWith(
                  color: scheme.onSurface.withValues(alpha: 0.38),
                ),
                todayTextStyle: dayText.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.bold,
                ),
                todayDecoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: scheme.primary, width: 1.5),
                ),
                selectedTextStyle: dayText.copyWith(
                  color: scheme.onPrimary,
                  fontWeight: FontWeight.bold,
                ),
                selectedDecoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: scheme.primary,
                ),
              ),
              calendarBuilders: CalendarBuilders<CalendarMarker>(
                markerBuilder: (context, day, markers) => markers.isEmpty
                    ? null
                    : Positioned(
                        bottom: 3,
                        child: Row(
                          key: Key('markers_${toLocal(day).toIso8601String()}'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final m in markers) _MarkerDot(marker: m),
                          ],
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 4),
            const _MarkerLegend(),
          ],
        ),
      ),
    );
  }
}

class _MarkerDot extends StatelessWidget {
  const _MarkerDot({required this.marker});

  final CalendarMarker marker;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (fill, border) = switch (marker) {
      CalendarMarker.completed => (scheme.primary, scheme.primary),
      CalendarMarker.planned => (Colors.transparent, scheme.primary),
      CalendarMarker.missed => (Colors.transparent, scheme.outline),
    };
    return Container(
      width: 7,
      height: 7,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        border: Border.all(color: border, width: 1.5),
      ),
    );
  }
}

class _MarkerLegend extends StatelessWidget {
  const _MarkerLegend();

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall;
    Widget item(CalendarMarker m, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _MarkerDot(marker: m),
        const SizedBox(width: 4),
        Text(label, style: style),
      ],
    );
    return Wrap(
      spacing: 16,
      alignment: WrapAlignment.center,
      children: [
        item(CalendarMarker.completed, 'Absolviert'),
        item(CalendarMarker.planned, 'Geplant'),
        item(CalendarMarker.missed, 'Verpasst'),
      ],
    );
  }
}

/// Planned and performed workouts of the selected day.
class _DayAgenda extends ConsumerWidget {
  const _DayAgenda({
    required this.day,
    required this.today,
    required this.events,
  });

  final DateTime day;
  final DateTime today;
  final DayEvents events;

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    ScheduledWorkout w,
  ) async {
    final result = await showScheduleSheet(context, day: day, existing: w);
    if (result != null) {
      await ref.read(scheduleRepositoryProvider).update(result);
    }
  }

  Future<void> _start(
    BuildContext context,
    WidgetRef ref,
    ScheduledWorkout w,
  ) async {
    final dayId = w.planDayId;
    if (dayId != null) {
      await startPlanDayWorkout(context, ref, dayId);
      return;
    }
    await ref.read(workoutActionsProvider).startOrResume();
    if (context.mounted) await context.push(AppRoutes.workout);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final sessions = [for (final o in events.sessions) o.session];
    final isToday = isSameDay(day, today);
    final isPast = day.isBefore(today);

    return SliverList.list(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
          child: Text(
            formatDate(day),
            key: const Key('agendaTitle'),
            style: theme.textTheme.titleMedium,
          ),
        ),
        if (events.isEmpty)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              'Kein Training an diesem Tag.',
              style: theme.textTheme.bodyMedium,
            ),
          ),
        for (final w in events.scheduled)
          _ScheduledTile(
            workout: w,
            done: isScheduledDone(w, sessions),
            missed: isPast,
            canStart: isToday,
            onStart: () => unawaited(_start(context, ref, w)),
            onEdit: () => unawaited(_edit(context, ref, w)),
            onDelete: () =>
                unawaited(ref.read(scheduleRepositoryProvider).delete(w.id)),
          ),
        for (final o in events.sessions) _SessionTile(overview: o),
      ],
    );
  }
}

String _scheduledTitle(ScheduledWorkout w) =>
    switch ((w.planName, w.planDayName)) {
      (final p?, final d?) => '$p · $d',
      (_, final d?) => d,
      _ => 'Freies Training',
    };

class _ScheduledTile extends StatelessWidget {
  const _ScheduledTile({
    required this.workout,
    required this.done,
    required this.missed,
    required this.canStart,
    required this.onStart,
    required this.onEdit,
    required this.onDelete,
  });

  final ScheduledWorkout workout;
  final bool done;
  final bool missed;
  final bool canStart;
  final VoidCallback onStart;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final time = workout.timeOfDayMinutes;
    final status = done
        ? 'erledigt'
        : missed
        ? 'verpasst'
        : 'geplant';
    final details = [
      if (time != null) '${formatTimeOfDay(time)} Uhr' else 'ohne Uhrzeit',
      status,
      ?workout.note,
    ];
    return Card(
      key: Key('scheduled_${workout.id}'),
      child: ListTile(
        leading: Icon(
          done
              ? Icons.event_available
              : missed
              ? Icons.event_busy
              : Icons.event,
          color: done ? scheme.primary : null,
        ),
        title: Text(_scheduledTitle(workout)),
        subtitle: Text(details.join(' · ')),
        onTap: onEdit,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (canStart && !done)
              IconButton.filledTonal(
                key: Key('startScheduled_${workout.id}'),
                tooltip: 'Training starten',
                icon: const Icon(Icons.play_arrow),
                onPressed: onStart,
              ),
            PopupMenuButton<void>(
              key: Key('scheduledMenu_${workout.id}'),
              tooltip: 'Optionen',
              itemBuilder: (context) => [
                PopupMenuItem(onTap: onEdit, child: const Text('Bearbeiten')),
                PopupMenuItem(onTap: onDelete, child: const Text('Löschen')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.overview});

  final SessionOverview overview;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = overview.session;
    final end = s.endedAt;
    final time = end == null
        ? 'seit ${formatClock(s.startedAt)} Uhr · läuft'
        : '${formatClock(s.startedAt)}–${formatClock(end)} Uhr · '
              '${formatDuration(end.difference(s.startedAt))}';
    final counts = [
      formatExerciseCount(overview.exerciseCount),
      formatSetCount(overview.workingSets),
      if (overview.volume > 0) formatVolume(overview.volume),
    ].join(' · ');
    final details = [time, counts];
    return Card(
      key: Key('session_${s.id}'),
      child: ListTile(
        leading: Icon(
          end == null ? Icons.timer_outlined : Icons.check_circle,
          color: scheme.primary,
        ),
        title: Text(overview.planDayName ?? 'Freies Training'),
        subtitle: Text(details.join('\n')),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_right),
        onTap: () => end == null
            ? unawaited(context.push(AppRoutes.workout))
            : context.go(AppRoutes.session(s.id)),
      ),
    );
  }
}
