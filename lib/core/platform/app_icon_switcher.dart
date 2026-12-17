import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:gym_tracker/domain/settings/app_icon_style.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_icon_switcher.g.dart';

/// Changes the launcher icon. Only Android supports this; elsewhere
/// [isSupported] is `false` and [apply] does nothing.
abstract interface class AppIconSwitcher {
  bool get isSupported;

  /// Shows [style] in the launcher (no-op if it is already active).
  Future<void> apply(AppIconStyle style);
}

/// Android: enables the activity-alias `.Icon<Name>` and disables the
/// others (`android/app/src/main/kotlin/.../MainActivity.kt`).
class MethodChannelAppIconSwitcher implements AppIconSwitcher {
  const MethodChannelAppIconSwitcher([
    this._channel = const MethodChannel('gym_tracker/app_icon'),
  ]);

  final MethodChannel _channel;

  @override
  bool get isSupported => true;

  @override
  Future<void> apply(AppIconStyle style) =>
      _channel.invokeMethod<void>('setIcon', <String, Object>{
        'icon': style.name,
        'all': [for (final s in AppIconStyle.values) s.name],
      });
}

class NoopAppIconSwitcher implements AppIconSwitcher {
  const NoopAppIconSwitcher();

  @override
  bool get isSupported => false;

  @override
  Future<void> apply(AppIconStyle style) async {}
}

@Riverpod(keepAlive: true)
AppIconSwitcher appIconSwitcher(Ref ref) {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return const MethodChannelAppIconSwitcher();
  }
  return const NoopAppIconSwitcher();
}
