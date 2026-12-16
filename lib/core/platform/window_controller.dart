import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'window_controller.g.dart';

/// Controls the host window. Only meaningful on desktop; on mobile all
/// operations are no-ops and [canResize] is `false`.
abstract interface class WindowController {
  bool get canResize;

  /// Resizes the window so its content area is [size] logical pixels.
  Future<void> setSize(Size size);
}

/// Windows implementation backed by the `gym_tracker/window` channel
/// registered in `windows/runner/flutter_window.cpp`.
class MethodChannelWindowController implements WindowController {
  const MethodChannelWindowController([
    this._channel = const MethodChannel('gym_tracker/window'),
  ]);

  final MethodChannel _channel;

  @override
  bool get canResize => true;

  @override
  Future<void> setSize(Size size) => _channel.invokeMethod<void>(
    'setSize',
    <String, double>{'width': size.width, 'height': size.height},
  );
}

class NoopWindowController implements WindowController {
  const NoopWindowController();

  @override
  bool get canResize => false;

  @override
  Future<void> setSize(Size size) async {}
}

@Riverpod(keepAlive: true)
WindowController windowController(Ref ref) {
  // The only place where the target platform decides the implementation.
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
    return const MethodChannelWindowController();
  }
  return const NoopWindowController();
}
