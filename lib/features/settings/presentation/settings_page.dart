import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/constants/app_info.dart';
import 'package:gym_tracker/core/platform/app_icon_switcher.dart';
import 'package:gym_tracker/core/platform/reminder_scheduler.dart';
import 'package:gym_tracker/core/platform/rest_notifications.dart';
import 'package:gym_tracker/core/platform/url_opener.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/backup/backup_models.dart';
import 'package:gym_tracker/domain/goals/weekly_goals.dart';
import 'package:gym_tracker/domain/reminders/training_reminders.dart';
import 'package:gym_tracker/domain/settings/preferences.dart';
import 'package:gym_tracker/features/settings/application/backup_service.dart';
import 'package:gym_tracker/features/workout/application/workout_providers.dart';
import 'package:gym_tracker/widgets/app_icon/app_icon_painter.dart';
import 'package:material_ui/material_ui.dart';

/// Rest time label: "45 s", "1:30 min".
String formatRestOption(int seconds) => seconds < 60
    ? '$seconds s'
    : '${formatCountdown(Duration(seconds: seconds))} min';

/// Settings (theme, training defaults) and backup export/import.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs =
        ref.watch(preferencesProvider).value ?? const UserPreferences();

    void save(UserPreferences updated) =>
        unawaited(ref.read(settingsRepositoryProvider).save(updated));

    return Scaffold(
      appBar: AppBar(title: const Text('Einstellungen')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              const _SectionTitle('Darstellung'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedButton<AppThemeMode>(
                  key: const Key('themeMode'),
                  showSelectedIcon: false,
                  segments: [
                    for (final mode in AppThemeMode.values)
                      ButtonSegment(
                        value: mode,
                        label: Text(mode.label),
                        icon: Icon(switch (mode) {
                          AppThemeMode.system => Icons.brightness_auto_outlined,
                          AppThemeMode.light => Icons.light_mode_outlined,
                          AppThemeMode.dark => Icons.dark_mode_outlined,
                        }),
                      ),
                  ],
                  selected: {prefs.themeMode},
                  onSelectionChanged: (s) =>
                      save(prefs.copyWith(themeMode: s.single)),
                ),
              ),
              if (ref.watch(appIconSwitcherProvider).isSupported) ...[
                const _SectionTitle('App-Icon'),
                _AppIconPicker(
                  selected: prefs.appIcon,
                  onSelected: (icon) {
                    save(prefs.copyWith(appIcon: icon));
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Das neue Icon erscheint in einigen Sekunden '
                            'auf dem Startbildschirm.',
                          ),
                        ),
                      );
                  },
                ),
              ],
              const _SectionTitle('Training'),
              SwitchListTile(
                key: const Key('restTimerEnabled'),
                secondary: const Icon(Icons.timer_outlined),
                title: const Text('Pausen-Timer'),
                subtitle: Text(
                  prefs.restTimerEnabled
                      ? 'Startet automatisch, wenn du einen Satz abhakst.'
                      : 'Aus: Du teilst deine Pausen selbst ein '
                            '(kein Timer, keine Benachrichtigungen).',
                ),
                value: prefs.restTimerEnabled,
                onChanged: (v) {
                  save(prefs.copyWith(restTimerEnabled: v));
                  // A rest that is running right now ends as well.
                  if (!v) ref.read(restTimerControllerProvider.notifier).stop();
                },
              ),
              if (prefs.restTimerEnabled) ...[
                _ChoiceSetting<int>(
                  title: 'Standard-Pausenzeit',
                  subtitle:
                      'Gilt für freie Trainings und neue Übungen in Plänen.',
                  options: kRestSecondsOptions,
                  selected: prefs.defaultRestSeconds,
                  label: formatRestOption,
                  keyPrefix: 'rest',
                  onSelected: (v) =>
                      save(prefs.copyWith(defaultRestSeconds: v)),
                ),
                if (ref.watch(restNotificationsProvider).isSupported)
                  SwitchListTile(
                    key: const Key('restNotifications'),
                    secondary: const Icon(Icons.notifications_active_outlined),
                    title: const Text('Benachrichtigung bei Pausenende'),
                    subtitle: const Text(
                      'Zeigt die Restzeit an und meldet sich mit Ton und '
                      'Vibration, wenn das Handy gesperrt ist oder du eine '
                      'andere App nutzt.',
                    ),
                    value: prefs.restNotifications,
                    onChanged: (v) {
                      save(prefs.copyWith(restNotifications: v));
                      if (v) {
                        unawaited(
                          ref
                              .read(restNotificationsProvider)
                              .requestPermission(),
                        );
                      }
                    },
                  ),
              ],
              _ChoiceSetting<int>(
                title: 'Muskelkarte „Heute“',
                subtitle:
                    'Ab wie vielen Übungen ein Muskel voll rot ist '
                    '(Nebenmuskel zählt halb).',
                options: kHeatmapSaturationOptions,
                selected: prefs.heatmapSaturation,
                label: (v) => '$v',
                keyPrefix: 'saturation',
                onSelected: (v) => save(prefs.copyWith(heatmapSaturation: v)),
              ),
              const _SectionTitle('Extras im Training'),
              SwitchListTile(
                key: const Key('setEffort'),
                secondary: const Icon(Icons.mood),
                title: const Text('Satz mit Smiley bewerten'),
                subtitle: const Text(
                  'Nach dem Abhaken: leicht, ging so oder kaum geschafft. '
                  'Fließt in den Vorschlag fürs nächste Mal ein.',
                ),
                value: prefs.setEffort,
                onChanged: (v) => save(prefs.copyWith(setEffort: v)),
              ),
              if (prefs.setEffort)
                SwitchListTile(
                  key: const Key('trainingAdvice'),
                  secondary: const Icon(Icons.tips_and_updates_outlined),
                  title: const Text('Empfehlungen am Trainingsende'),
                  subtitle: const Text(
                    'Mehr, gleich viel oder weniger Gewicht – je nach '
                    'Smileys und geschafften Wiederholungen.',
                  ),
                  value: prefs.trainingAdvice,
                  onChanged: (v) => save(prefs.copyWith(trainingAdvice: v)),
                ),
              SwitchListTile(
                key: const Key('oppositeExercise'),
                secondary: const Icon(Icons.swap_horiz),
                title: const Text('Gegenrichtung anbieten'),
                subtitle: const Text(
                  'Bei Geräten mit zwei Richtungen, z. B. Butterfly und '
                  'Butterfly Reverse.',
                ),
                value: prefs.oppositeExercise,
                onChanged: (v) => save(prefs.copyWith(oppositeExercise: v)),
              ),
              SwitchListTile(
                key: const Key('oneSided'),
                secondary: const Icon(Icons.back_hand_outlined),
                title: const Text('Einseitig trainieren (L/R)'),
                subtitle: const Text(
                  'Nur links oder nur rechts, z. B. bei einer Verletzung. '
                  'Im Training über das Menü der Übung (drei Punkte).',
                ),
                value: prefs.oneSided,
                onChanged: (v) => save(prefs.copyWith(oneSided: v)),
              ),
              const _SectionTitle('Wochenziele'),
              _ChoiceSetting<int>(
                title: 'Trainings pro Woche',
                subtitle: 'Wird auf „Heute“ mit deinem Fortschritt angezeigt.',
                options: kWeeklyTrainingGoalOptions,
                selected: prefs.weeklyTrainingGoal,
                label: (v) => v == 0 ? 'Aus' : '$v',
                keyPrefix: 'weeklyTrainingGoal',
                onSelected: (v) => save(prefs.copyWith(weeklyTrainingGoal: v)),
              ),
              _ChoiceSetting<int>(
                title: 'Sätze pro Muskelgruppe',
                subtitle:
                    'Arbeitssätze pro Woche für Brust, Rücken, Schultern, '
                    'Arme, Beine und Bauch (Nebenmuskel zählt halb).',
                options: kWeeklySetGoalOptions,
                selected: prefs.weeklySetGoal,
                label: (v) => v == 0 ? 'Aus' : '$v',
                keyPrefix: 'weeklySetGoal',
                onSelected: (v) => save(prefs.copyWith(weeklySetGoal: v)),
              ),
              if (ref.watch(reminderSchedulerProvider).isSupported) ...[
                const _SectionTitle('Erinnerungen'),
                SwitchListTile(
                  key: const Key('trainingReminders'),
                  secondary: const Icon(Icons.event_available_outlined),
                  title: const Text('Geplante Trainings'),
                  subtitle: const Text(
                    'Benachrichtigung vor Trainings, die du im Kalender '
                    'geplant hast. Erledigte Trainings werden übersprungen.',
                  ),
                  value: prefs.trainingReminders,
                  onChanged: (v) {
                    save(prefs.copyWith(trainingReminders: v));
                    if (v) {
                      unawaited(
                        ref.read(reminderSchedulerProvider).requestPermission(),
                      );
                    }
                  },
                ),
                if (prefs.trainingReminders) ...[
                  _ChoiceSetting<int>(
                    title: 'Zeitpunkt',
                    subtitle: 'Für Trainings mit Uhrzeit.',
                    options: kReminderLeadOptions,
                    selected: prefs.reminderLeadMinutes,
                    label: formatReminderLead,
                    keyPrefix: 'reminderLead',
                    onSelected: (v) =>
                        save(prefs.copyWith(reminderLeadMinutes: v)),
                  ),
                  _ChoiceSetting<int>(
                    title: 'Tage ohne Uhrzeit',
                    subtitle: 'Erinnerung am Morgen bzw. zur gewählten Zeit.',
                    options: kReminderHourOptions,
                    selected: prefs.reminderHour,
                    label: (v) => '$v Uhr',
                    keyPrefix: 'reminderHour',
                    onSelected: (v) => save(prefs.copyWith(reminderHour: v)),
                  ),
                ],
              ],
              const _SectionTitle('Daten'),
              const _BackupSection(),
              const _SectionTitle('Über'),
              const ListTile(
                leading: Icon(Icons.lock_outline),
                title: Text('Deine Daten bleiben auf diesem Gerät'),
                subtitle: Text(
                  'Kein Konto, keine Cloud. Sichere deine Daten regelmäßig '
                  'über „Sicherung exportieren“.',
                ),
              ),
              ListTile(
                key: const Key('showWelcome'),
                leading: const Icon(Icons.waving_hand_outlined),
                title: const Text('Einführung ansehen'),
                onTap: () => context.go(AppRoutes.welcome),
              ),
              ListTile(
                key: const Key('licenses'),
                leading: const Icon(Icons.description_outlined),
                title: const Text('Open-Source-Lizenzen'),
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'Gym Tracker',
                  applicationVersion: kAppVersion,
                ),
              ),
              ListTile(
                key: const Key('appVersion'),
                leading: const Icon(Icons.info_outline),
                title: const Text('Version $kAppVersion'),
                subtitle: const Text('Neue Versionen auf GitHub ansehen'),
                trailing: const Icon(Icons.open_in_new),
                onTap: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final opened = await ref
                      .read(urlOpenerProvider)
                      .open(kReleasesUri);
                  if (!opened) {
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text('Link konnte nicht geöffnet werden'),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppIconPicker extends StatelessWidget {
  const _AppIconPicker({required this.selected, required this.onSelected});

  final AppIconStyle selected;
  final ValueChanged<AppIconStyle> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Wrap(
        spacing: 4,
        runSpacing: 8,
        children: [
          for (final icon in AppIconStyle.selectable)
            InkWell(
              key: Key('appIcon_${icon.name}'),
              borderRadius: BorderRadius.circular(16),
              onTap: icon == selected ? null : () => onSelected(icon),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: SizedBox(
                  width: 76,
                  child: Column(
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            width: 3,
                            color: icon == selected
                                ? theme.colorScheme.primary
                                : Colors.transparent,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: AppIconPreview(style: icon, size: 56),
                        ),
                      ),
                      const SizedBox(height: 4),
                      // One line; long names shrink instead of breaking
                      // mid-word with large system fonts.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          icon.label,
                          maxLines: 1,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: icon == selected
                                ? FontWeight.w600
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}

class _ChoiceSetting<T> extends StatelessWidget {
  const _ChoiceSetting({
    required this.title,
    required this.subtitle,
    required this.options,
    required this.selected,
    required this.label,
    required this.keyPrefix,
    required this.onSelected,
  });

  final String title;
  final String subtitle;
  final List<T> options;
  final T selected;
  final String Function(T) label;
  final String keyPrefix;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.bodyLarge),
          Text(
            subtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in options)
                ChoiceChip(
                  key: Key('${keyPrefix}_$option'),
                  label: Text(label(option)),
                  selected: option == selected,
                  onSelected: (_) => onSelected(option),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BackupSection extends ConsumerStatefulWidget {
  const _BackupSection();

  @override
  ConsumerState<_BackupSection> createState() => _BackupSectionState();
}

class _BackupSectionState extends ConsumerState<_BackupSection> {
  bool _busy = false;
  bool _showProgress = false;

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(Future<void> Function(BackupService service) action) async {
    if (_busy) return;
    setState(() => _busy = _showProgress = true);
    try {
      await action(ref.read(backupServiceProvider));
    } on BackupFormatException catch (e) {
      _message(e.message);
    } on Object catch (e) {
      _message('Fehler: $e');
    } finally {
      if (mounted) setState(() => _busy = _showProgress = false);
    }
  }

  Future<void> _export(BackupService service) async {
    if (await service.exportToFile()) _message('Sicherung gespeichert');
  }

  Future<void> _import(BackupService service) async {
    if (await service.hasRunningWorkout()) {
      _message('Bitte zuerst das laufende Training beenden.');
      return;
    }
    final data = await service.pickBackup();
    if (data == null || !mounted) return;
    // No progress bar while the user decides.
    setState(() => _showProgress = false);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => _ConfirmImportDialog(data: data),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _showProgress = true);
    await service.importBackup(data);
    _message('Sicherung wiederhergestellt');
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ListTile(
        key: const Key('exportBackup'),
        enabled: !_busy,
        leading: const Icon(Icons.upload_file_outlined),
        title: const Text('Sicherung exportieren'),
        subtitle: const Text(
          'Speichert alle Trainings, Pläne, eigenen Übungen und '
          'Einstellungen in einer Datei.',
        ),
        onTap: () => unawaited(_run(_export)),
      ),
      ListTile(
        key: const Key('importBackup'),
        enabled: !_busy,
        leading: const Icon(Icons.restore_outlined),
        title: const Text('Sicherung wiederherstellen'),
        subtitle: const Text(
          'Ersetzt alle aktuellen Daten durch die Sicherung. Vorher wird '
          'automatisch eine Kopie der aktuellen Daten angelegt.',
        ),
        onTap: () => unawaited(_run(_import)),
      ),
      if (_showProgress) const LinearProgressIndicator(),
    ],
  );
}

class _ConfirmImportDialog extends StatelessWidget {
  const _ConfirmImportDialog({required this.data});

  final BackupData data;

  @override
  Widget build(BuildContext context) {
    final counts = BackupCounts.of(data);
    return AlertDialog(
      title: const Text('Sicherung wiederherstellen?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sicherung vom ${formatDate(data.exportedAt)}, '
            '${formatClock(data.exportedAt)} Uhr:',
          ),
          const SizedBox(height: 8),
          Text(
            key: const Key('importSummary'),
            '${formatCount(counts.sessions, 'Training', 'Trainings')} '
            '(${formatSetCount(counts.sets)})\n'
            '${formatCount(counts.plans, 'Plan', 'Pläne')}\n'
            '${formatCount(counts.customExercises, 'eigene Übung', 'eigene Übungen')}\n'
            '${formatCount(counts.scheduled, 'geplanter Termin', 'geplante Termine')}\n'
            '${formatCount(counts.bodyMeasurements, 'Körpermaß', 'Körpermaße')}',
          ),
          const SizedBox(height: 12),
          const Text(
            'Alle aktuellen Daten in der App werden ersetzt. Eine Kopie der '
            'aktuellen Daten wird vorher automatisch gespeichert.',
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          key: const Key('confirmImport'),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Wiederherstellen'),
        ),
      ],
    );
  }
}
