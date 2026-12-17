import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/settings/app_icon_style.dart';
import 'package:gym_tracker/domain/settings/preferences.dart';

void main() {
  test('defaults', () {
    const p = UserPreferences();
    expect(p.themeMode, AppThemeMode.system);
    expect(p.heatmapSaturation, 3);
    expect(p.defaultRestSeconds, 90);
    expect(p.appIcon, AppIconStyle.progress);
  });

  test('storage round trip', () {
    const p = UserPreferences(
      themeMode: AppThemeMode.dark,
      heatmapSaturation: 5,
      defaultRestSeconds: 150,
      appIcon: AppIconStyle.kettlebell,
    );
    expect(UserPreferences.fromStorage(p.toStorage()), p);
    expect(p.toStorage()['app_icon'], 'kettlebell');
  });

  test('missing or invalid values fall back to the defaults', () {
    expect(UserPreferences.fromStorage(const {}), const UserPreferences());
    expect(
      UserPreferences.fromStorage(const {
        'theme_mode': 'purple',
        'heatmap_saturation': '7',
        'default_rest_seconds': '5',
        'app_icon': 'unknown',
      }),
      const UserPreferences(),
    );
  });

  test('icons that are not selectable fall back to the default', () {
    for (final style in AppIconStyle.values) {
      final stored = UserPreferences.fromStorage({'app_icon': style.name});
      expect(
        stored.appIcon,
        AppIconStyle.selectable.contains(style)
            ? style
            : AppIconStyle.defaultStyle,
      );
    }
    expect(AppIconStyle.selectable, contains(AppIconStyle.defaultStyle));
  });

  test('rest notifications: default on, stored as true/false', () {
    expect(const UserPreferences().restNotifications, isTrue);
    expect(
      UserPreferences.fromStorage(const {'rest_notifications': 'false'})
          .restNotifications,
      isFalse,
    );
    expect(
      UserPreferences.fromStorage(const {'rest_notifications': 'kaputt'})
          .restNotifications,
      isTrue,
    );
    expect(
      const UserPreferences(restNotifications: false)
          .toStorage()['rest_notifications'],
      'false',
    );
  });

  test('rest timer: default on, stored as true/false', () {
    expect(const UserPreferences().restTimerEnabled, isTrue);
    expect(
      UserPreferences.fromStorage(const {'rest_timer_enabled': 'false'})
          .restTimerEnabled,
      isFalse,
    );
    expect(
      const UserPreferences(restTimerEnabled: false)
          .toStorage()['rest_timer_enabled'],
      'false',
    );
  });

  test('onboarding: default not done, stored as true/false', () {
    expect(const UserPreferences().onboardingDone, isFalse);
    expect(
      UserPreferences.fromStorage(const {'onboarding_done': 'true'})
          .onboardingDone,
      isTrue,
    );
    expect(
      const UserPreferences(onboardingDone: true)
          .toStorage()['onboarding_done'],
      'true',
    );
  });

  test('the removed muscle-map icon falls back to the default', () {
    expect(
      UserPreferences.fromStorage(const {'app_icon': 'muscle'}).appIcon,
      AppIconStyle.defaultStyle,
    );
  });
}
