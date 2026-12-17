/// Selectable launcher icons. Stored by `name` and used for the Android
/// activity-alias names (`.Icon<Name>`) – never rename values.
enum AppIconStyle {
  classic('Hantel'),
  light('Hantel hell'),
  plate('Hantelscheibe'),
  kettlebell('Kettlebell'),
  muscle('Muskelkarte'),
  progress('Fortschritt');

  const AppIconStyle(this.label);

  final String label;

  /// Icon of a fresh install (and of the Windows exe).
  static const AppIconStyle defaultStyle = AppIconStyle.progress;

  /// Offered in the settings. `muscle` waits for its redesign to be approved.
  static const List<AppIconStyle> selectable = [
    progress,
    classic,
    light,
    plate,
    kettlebell,
  ];

  /// Android resource / alias suffix, e.g. `ic_launcher_progress`.
  String get resourceName => 'ic_launcher_$name';
}
