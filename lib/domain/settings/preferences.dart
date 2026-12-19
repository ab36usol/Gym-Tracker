import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:gym_tracker/domain/goals/weekly_goals.dart'
    show kWeeklySetGoalOptions, kWeeklyTrainingGoalOptions;
import 'package:gym_tracker/domain/reminders/training_reminders.dart'
    show kReminderHourOptions, kReminderLeadOptions;
import 'package:gym_tracker/domain/settings/app_icon_style.dart';
import 'package:gym_tracker/domain/workout/workout_logic.dart';

part 'preferences.freezed.dart';

/// Light/dark mode. Stored by `name` – never rename values.
enum AppThemeMode {
  system('System'),
  light('Hell'),
  dark('Dunkel');

  const AppThemeMode(this.label);

  final String label;
}

/// Allowed heatmap thresholds (exercises until a muscle is fully red).
const List<int> kHeatmapSaturationOptions = [2, 3, 4, 5];

/// Allowed default rest times in seconds.
const List<int> kRestSecondsOptions = [45, 60, 90, 120, 150, 180, 240];

/// User settings. Stored as key/value text (`toStorage` / `fromStorage`);
/// unknown or invalid values fall back to the defaults.
@freezed
abstract class UserPreferences with _$UserPreferences {
  const factory UserPreferences({
    @Default(AppThemeMode.system) AppThemeMode themeMode,
    @Default(3) int heatmapSaturation,
    @Default(kDefaultRestSeconds) int defaultRestSeconds,
    @Default(AppIconStyle.defaultStyle) AppIconStyle appIcon,

    /// Start the rest timer automatically after ticking a set. Off = the
    /// user times the rests themselves (no timer, no notifications).
    @Default(true) bool restTimerEnabled,

    /// Notify at the end of a rest while the app is in the background.
    @Default(true) bool restNotifications,

    /// The welcome intro was shown (or skipped) once.
    @Default(false) bool onboardingDone,

    /// Trainings per week shown on "Heute" (0 = no goal).
    @Default(3) int weeklyTrainingGoal,

    /// Working sets per muscle group and week (0 = no goal).
    @Default(0) int weeklySetGoal,

    /// Notify before planned trainings (Android).
    @Default(true) bool trainingReminders,

    /// Minutes before a planned training with a time.
    @Default(60) int reminderLeadMinutes,

    /// Reminder hour for planned days without a time.
    @Default(9) int reminderHour,

    /// Extras in the workout: three smileys after each set.
    @Default(true) bool setEffort,

    /// Advice (more/less weight) after finishing, based on the smileys.
    @Default(true) bool trainingAdvice,

    /// Button for the second direction of a machine (butterfly, …).
    @Default(true) bool oppositeExercise,

    /// One-sided sets (L / R), e.g. with an injured hand.
    @Default(false) bool oneSided,
  }) = _UserPreferences;

  const UserPreferences._();

  static const String themeModeKey = 'theme_mode';
  static const String heatmapSaturationKey = 'heatmap_saturation';
  static const String defaultRestSecondsKey = 'default_rest_seconds';
  static const String appIconKey = 'app_icon';
  static const String restTimerEnabledKey = 'rest_timer_enabled';
  static const String restNotificationsKey = 'rest_notifications';
  static const String onboardingDoneKey = 'onboarding_done';
  static const String weeklyTrainingGoalKey = 'weekly_training_goal';
  static const String weeklySetGoalKey = 'weekly_set_goal';
  static const String trainingRemindersKey = 'training_reminders';
  static const String reminderLeadMinutesKey = 'reminder_lead_minutes';
  static const String reminderHourKey = 'reminder_hour';
  static const String setEffortKey = 'set_effort';
  static const String trainingAdviceKey = 'training_advice';
  static const String oppositeExerciseKey = 'opposite_exercise';
  static const String oneSidedKey = 'one_sided';

  /// Parses stored values; anything missing or invalid uses the default.
  factory UserPreferences.fromStorage(Map<String, String> values) {
    const defaults = UserPreferences();
    final theme = AppThemeMode.values
        .where((m) => m.name == values[themeModeKey])
        .firstOrNull;
    final saturation = int.tryParse(values[heatmapSaturationKey] ?? '');
    final rest = int.tryParse(values[defaultRestSecondsKey] ?? '');
    final icon = AppIconStyle.selectable
        .where((s) => s.name == values[appIconKey])
        .firstOrNull;
    bool flag(String key, bool fallback) => switch (values[key]) {
      'true' => true,
      'false' => false,
      _ => fallback,
    };
    int option(String key, List<int> options, int fallback) {
      final value = int.tryParse(values[key] ?? '');
      return value != null && options.contains(value) ? value : fallback;
    }

    return UserPreferences(
      themeMode: theme ?? defaults.themeMode,
      heatmapSaturation:
          saturation != null && kHeatmapSaturationOptions.contains(saturation)
          ? saturation
          : defaults.heatmapSaturation,
      defaultRestSeconds: rest != null && rest >= 15 && rest <= 600
          ? rest
          : defaults.defaultRestSeconds,
      appIcon: icon ?? defaults.appIcon,
      restTimerEnabled: flag(restTimerEnabledKey, defaults.restTimerEnabled),
      restNotifications: flag(restNotificationsKey, defaults.restNotifications),
      onboardingDone: flag(onboardingDoneKey, defaults.onboardingDone),
      weeklyTrainingGoal: option(
        weeklyTrainingGoalKey,
        kWeeklyTrainingGoalOptions,
        defaults.weeklyTrainingGoal,
      ),
      weeklySetGoal: option(
        weeklySetGoalKey,
        kWeeklySetGoalOptions,
        defaults.weeklySetGoal,
      ),
      trainingReminders: flag(trainingRemindersKey, defaults.trainingReminders),
      reminderLeadMinutes: option(
        reminderLeadMinutesKey,
        kReminderLeadOptions,
        defaults.reminderLeadMinutes,
      ),
      reminderHour: option(
        reminderHourKey,
        kReminderHourOptions,
        defaults.reminderHour,
      ),
      setEffort: flag(setEffortKey, defaults.setEffort),
      trainingAdvice: flag(trainingAdviceKey, defaults.trainingAdvice),
      oppositeExercise: flag(oppositeExerciseKey, defaults.oppositeExercise),
      oneSided: flag(oneSidedKey, defaults.oneSided),
    );
  }

  Map<String, String> toStorage() => {
    themeModeKey: themeMode.name,
    heatmapSaturationKey: '$heatmapSaturation',
    defaultRestSecondsKey: '$defaultRestSeconds',
    appIconKey: appIcon.name,
    restTimerEnabledKey: '$restTimerEnabled',
    restNotificationsKey: '$restNotifications',
    onboardingDoneKey: '$onboardingDone',
    weeklyTrainingGoalKey: '$weeklyTrainingGoal',
    weeklySetGoalKey: '$weeklySetGoal',
    trainingRemindersKey: '$trainingReminders',
    reminderLeadMinutesKey: '$reminderLeadMinutes',
    reminderHourKey: '$reminderHour',
    setEffortKey: '$setEffort',
    trainingAdviceKey: '$trainingAdvice',
    oppositeExerciseKey: '$oppositeExercise',
    oneSidedKey: '$oneSided',
  };

  /// Threshold as used by `muscleHeatmapIntensity`.
  double get heatmapSaturationPoints => heatmapSaturation.toDouble();
}
