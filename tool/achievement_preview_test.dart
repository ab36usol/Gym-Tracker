// Renders a preview sheet of the planned achievement badges (design draft).
// Run: flutter test tool/achievement_preview_test.dart
// Output path: env ACHIEVEMENT_PREVIEW (default build/achievement_preview.png).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/widgets/achievement_badge/achievement_badge_painter.dart';
import 'package:material_ui/material_ui.dart';

class _Idea {
  const _Idea(
    this.name,
    this.text,
    this.accent,
    this.emblems, {
    this.tiers = const [],
    this.secret = false,
  });

  final String name;
  final String text;
  final Color accent;

  /// One per tier (or one for a single badge).
  final List<BadgeEmblem> emblems;
  final List<BadgeTier> tiers;
  final bool secret;
}

const _all = BadgeTier.values;
IconEmblem _i(IconData icon) => IconEmblem(icon);

const _sections = <String, List<_Idea>>{
  'Dranbleiben': [
    _Idea('Erster Schritt', 'Dein erstes Training', Color(0xFFE53935), [
      IconEmblem(Icons.flag),
    ]),
    _Idea('Eisenfresser', 'Trainings: 10 / 50 / 100 / 250', Color(0xFFC62828), [
      IconEmblem(Icons.fitness_center),
    ], tiers: _all),
    _Idea(
      'Serientäter',
      'Wochen in Folge: 4 / 12 / 26 / 52',
      Color(0xFFEF6C00),
      [IconEmblem(Icons.local_fire_department)],
      tiers: _all,
    ),
    _Idea(
      'Satzsammler',
      'Arbeitssätze: 500 / 2.000 / 5.000 / 10.000',
      Color(0xFF6D4C41),
      [IconEmblem(Icons.repeat)],
      tiers: _all,
    ),
  ],
  'Schwerlast (Gesamtvolumen)': [
    _Idea(
      'Schwerlast',
      '10 t Lastwagen · 150 t Blauwal · 400 t Jumbojet · 2.900 t Mondrakete',
      Color(0xFF3949AB),
      [
        IconEmblem(Icons.local_shipping),
        IconEmblem(Icons.water),
        IconEmblem(Icons.flight),
        IconEmblem(Icons.rocket_launch),
      ],
      tiers: _all,
    ),
  ],
  'Kraft & Rekorde': [
    _Idea(
      'Rekordjäger',
      'Neue Rekorde: 5 / 25 / 100 / 250',
      Color(0xFFFF8F00),
      [IconEmblem(Icons.emoji_events)],
      tiers: _all,
    ),
    _Idea(
      'Bankdrücker',
      'Bankdrücken mit 50 / 75 / 100 kg',
      Color(0xFF5E35B1),
      [TextEmblem('50'), TextEmblem('75'), TextEmblem('100')],
      tiers: [BadgeTier.bronze, BadgeTier.silver, BadgeTier.gold],
    ),
    _Idea('100-kg-Club', 'Ein Arbeitssatz mit 100 kg', Color(0xFFB71C1C), [
      TextEmblem('100'),
    ]),
    _Idea(
      'Big Three',
      'Bank + Kniebeuge + Kreuzheben (1RM): 300 / 400 / 500 / 600 kg',
      Color(0xFF4E342E),
      [
        TextEmblem('300'),
        TextEmblem('400'),
        TextEmblem('500'),
        TextEmblem('600'),
      ],
      tiers: _all,
    ),
    _Idea(
      'Eigengewicht bezwungen',
      'Bankdrücken 1× · Kniebeuge 1,5× · Kreuzheben 2× Körpergewicht',
      Color(0xFF00838F),
      [TextEmblem('1×'), TextEmblem('1,5×'), TextEmblem('2×')],
      tiers: [BadgeTier.bronze, BadgeTier.silver, BadgeTier.gold],
    ),
  ],
  'Muskeln & Vielfalt': [
    _Idea(
      'Kartograf',
      'Jeden Muskel der Muskelkarte mindestens einmal trainiert',
      Color(0xFF00897B),
      [IconEmblem(Icons.accessibility_new)],
    ),
    _Idea(
      'Allrounder',
      'Alle Muskelgruppen in einer Woche: 1 / 5 / 20 Wochen',
      Color(0xFF2E7D32),
      [IconEmblem(Icons.all_inclusive)],
      tiers: [BadgeTier.bronze, BadgeTier.silver, BadgeTier.gold],
    ),
    _Idea(
      'Entdecker',
      'Verschiedene Übungen: 10 / 25 / 50',
      Color(0xFF43A047),
      [IconEmblem(Icons.explore)],
      tiers: [BadgeTier.bronze, BadgeTier.silver, BadgeTier.gold],
    ),
    _Idea(
      'Beintag-Held',
      'Never skip leg day: Beine 4 / 12 / 26 Wochen in Folge',
      Color(0xFF5D4037),
      [IconEmblem(Icons.airline_seat_legroom_extra)],
      tiers: [BadgeTier.bronze, BadgeTier.silver, BadgeTier.gold],
    ),
    _Idea(
      'Echter Enjoyer',
      'Eine Übung in 25 / 50 / 100 Trainings',
      Color(0xFFD81B60),
      [IconEmblem(Icons.favorite)],
      tiers: [BadgeTier.bronze, BadgeTier.silver, BadgeTier.gold],
    ),
  ],
  'Gewohnheiten (teils geheim)': [
    _Idea(
      'Frühaufsteher',
      '10 Trainings vor 10 Uhr begonnen',
      Color(0xFFF9A825),
      [IconEmblem(Icons.wb_twilight)],
    ),
    _Idea('Nachteule', '10 Trainings ab 19 Uhr begonnen', Color(0xFF283593), [
      IconEmblem(Icons.bedtime),
    ], secret: true),
    _Idea('Wochenendkrieger', '20 Trainings am Wochenende', Color(0xFF6A1B9A), [
      IconEmblem(Icons.weekend),
    ]),
    _Idea(
      'Express',
      'Unter 30 Minuten, mindestens 12 Sätze',
      Color(0xFFE64A19),
      [IconEmblem(Icons.bolt)],
    ),
    _Idea('Marathon', 'Ein Training über 2 Stunden', Color(0xFF00695C), [
      IconEmblem(Icons.hourglass_bottom),
    ], secret: true),
    _Idea('Comeback', 'Nach 3 Wochen Pause wieder da', Color(0xFF546E7A), [
      IconEmblem(Icons.replay),
    ], secret: true),
    _Idea('Silvester-Pump', 'Training am 31.12. oder 1.1.', Color(0xFF7B1FA2), [
      IconEmblem(Icons.celebration),
    ], secret: true),
    _Idea(
      'Jahrestag',
      'Ein Jahr seit deinem ersten Training',
      Color(0xFFAD1457),
      [IconEmblem(Icons.cake)],
    ),
    _Idea(
      'Planer',
      '10 geplante Kalender-Trainings erledigt',
      Color(0xFF1E88E5),
      [IconEmblem(Icons.event_available)],
    ),
    _Idea(
      'Am Ball',
      'Körpergewicht an 10 / 30 / 100 Tagen eingetragen',
      Color(0xFF0097A7),
      [IconEmblem(Icons.monitor_weight)],
      tiers: [BadgeTier.bronze, BadgeTier.silver, BadgeTier.gold],
    ),
  ],
};

class _Badge extends StatelessWidget {
  const _Badge(this.painter, {this.size = 84});

  final AchievementBadgePainter painter;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: painter);
}

class _Sheet extends StatelessWidget {
  const _Sheet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget idea(_Idea i) {
      final badges = <Widget>[
        if (i.tiers.isEmpty)
          _Badge(
            AchievementBadgePainter(emblem: i.emblems.first, accent: i.accent),
          )
        else
          for (final (n, t) in i.tiers.indexed)
            _Badge(
              AchievementBadgePainter(
                emblem: i.emblems[n < i.emblems.length ? n : 0],
                accent: i.accent,
                tier: t,
              ),
            ),
      ];
      return Container(
        width: i.tiers.length > 2 ? 520 : 400,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(i.name, style: theme.textTheme.titleMedium),
                if (i.secret) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF37474F),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'geheim',
                      style: TextStyle(color: Colors.white, fontSize: 11),
                    ),
                  ),
                ],
              ],
            ),
            Text(i.text, style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            Wrap(spacing: 10, children: badges),
          ],
        ),
      );
    }

    return Container(
      color: const Color(0xFFFFF8F6),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Abzeichen – Entwurf', style: theme.textTheme.headlineMedium),
          const SizedBox(height: 4),
          const Text(
            'Rand = Stufe (Bronze · Silber · Gold · Platin), Farbe = '
            'Kategorie, Sterne = Stufe. Einzel-Abzeichen haben einen Rand in '
            'ihrer Farbe.',
          ),
          const SizedBox(height: 12),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('So sehen gesperrte / geheime Abzeichen aus:  '),
              const _Badge(
                AchievementBadgePainter(
                  emblem: IconEmblem(Icons.local_fire_department),
                  accent: Color(0xFFEF6C00),
                  tier: BadgeTier.gold,
                  state: BadgeState.locked,
                ),
                size: 64,
              ),
              const SizedBox(width: 12),
              _Badge(
                AchievementBadgePainter(
                  emblem: _i(Icons.bedtime),
                  accent: const Color(0xFF283593),
                  state: BadgeState.secret,
                ),
                size: 64,
              ),
            ],
          ),
          for (final MapEntry(key: title, value: ideas)
              in _sections.entries) ...[
            const SizedBox(height: 20),
            Text(title, style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [for (final i in ideas) idea(i)],
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> _loadFonts() async {
  final dir =
      '${Platform.environment['FLUTTER_ROOT'] ?? r'C:\Users\Alexa\flutter'}'
      '/bin/cache/artifacts/material_fonts';
  Future<ByteData> font(String file) async =>
      ByteData.sublistView(await File('$dir/$file').readAsBytes());
  final roboto = FontLoader('Roboto');
  for (final f in [
    'roboto-regular.ttf',
    'roboto-medium.ttf',
    'roboto-bold.ttf',
    'roboto-black.ttf',
  ]) {
    if (File('$dir/$f').existsSync()) roboto.addFont(font(f));
  }
  await roboto.load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(font('materialicons-regular.otf'))).load();
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('achievement preview', (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(1140, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorSchemeSeed: const Color(0xFFC62828),
          fontFamily: 'Roboto',
        ),
        home: Material(
          child: SingleChildScrollView(
            child: RepaintBoundary(key: key, child: const _Sheet()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(key),
    );
    final out =
        Platform.environment['ACHIEVEMENT_PREVIEW'] ??
        'build/achievement_preview.png';
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.5);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File(out)
        ..createSync(recursive: true)
        ..writeAsBytesSync(data!.buffer.asUint8List());
    });
  });
}
