import 'package:freezed_annotation/freezed_annotation.dart';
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

    /// Notify at the end of a rest while the app is in the background.
    @Default(true) bool restNotifications,
  }) = _UserPreferences;

  const UserPreferences._();

  static const String themeModeKey = 'theme_mode';
  static const String heatmapSaturationKey = 'heatmap_saturation';
  static const String defaultRestSecondsKey = 'default_rest_seconds';
  static const String appIconKey = 'app_icon';
  static const String restNotificationsKey = 'rest_notifications';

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
    final notify = switch (values[restNotificationsKey]) {
      'true' => true,
      'false' => false,
      _ => defaults.restNotifications,
    };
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
      restNotifications: notify,
    );
  }

  Map<String, String> toStorage() => {
    themeModeKey: themeMode.name,
    heatmapSaturationKey: '$heatmapSaturation',
    defaultRestSecondsKey: '$defaultRestSeconds',
    appIconKey: appIcon.name,
    restNotificationsKey: '$restNotifications',
  };

  /// Threshold as used by `muscleHeatmapIntensity`.
  double get heatmapSaturationPoints => heatmapSaturation.toDouble();
}
