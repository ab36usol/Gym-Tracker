import 'dart:ui' show Size;

/// Layout breakpoints shared by all screens.
abstract final class Breakpoints {
  /// Below this width the phone layout (bottom navigation) is used.
  static const double compact = 600;

  /// From this width, pages may show two panes side by side.
  static const double expanded = 840;
}

/// Window sizes for the debug "phone preview" toggle on desktop.
abstract final class DebugWindowSizes {
  static const Size phone = Size(400, 850);
  static const Size desktop = Size(1280, 800);
}
