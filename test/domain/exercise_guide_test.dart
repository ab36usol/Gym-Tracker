import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/exercises/exercise_guide.dart';
import 'package:gym_tracker/domain/exercises/video_link.dart';

void main() {
  group('parseExerciseGuides', () {
    test('parses steps, tips and mistakes', () {
      final guides = parseExerciseGuides('''
        {"version": 1, "guides": {"squat": {
          "steps": ["Runter", "Hoch"],
          "tips": ["Tief atmen"],
          "mistakes": ["Knie nach innen"]
        }}}''');
      final squat = guides['squat']!;
      expect(squat.steps, ['Runter', 'Hoch']);
      expect(squat.tips, ['Tief atmen']);
      expect(squat.mistakes, ['Knie nach innen']);
    });

    test('tips and mistakes are optional', () {
      final guides = parseExerciseGuides('{"guides": {"a": {"steps": ["x"]}}}');
      expect(guides['a']!.tips, isEmpty);
      expect(guides['a']!.mistakes, isEmpty);
    });

    test('rejects invalid content', () {
      for (final source in [
        '[]',
        '{"version": 1}',
        '{"guides": {"a": {"steps": []}}}',
        '{"guides": {"a": {"steps": ["ok", 3]}}}',
        '{"guides": {"a": {"steps": ["ok"], "tips": [" "]}}}',
        '{"guides": {"a": "steps"}}',
      ]) {
        expect(
          () => parseExerciseGuides(source),
          throwsFormatException,
          reason: source,
        );
      }
    });
  });

  group('shipped guide asset', () {
    late Map<String, ExerciseGuide> guides;
    late Set<String> seedKeys;

    setUpAll(() async {
      guides = parseExerciseGuides(
        await File(kExerciseGuideAsset).readAsString(),
      );
      final seed = jsonDecode(
        await File('assets/seed/exercises.json').readAsString(),
      ) as Object;
      final list = seed is Map ? seed['exercises'] as List : seed as List;
      seedKeys = {for (final e in list) (e as Map)['key'] as String};
    });

    test('every built-in exercise has a complete guide', () {
      expect(guides.keys.toSet(), seedKeys);
      for (final MapEntry(:key, value: guide) in guides.entries) {
        expect(guide.steps.length, greaterThanOrEqualTo(3), reason: key);
        expect(guide.tips, isNotEmpty, reason: key);
        expect(guide.mistakes, isNotEmpty, reason: key);
      }
    });

    test('texts avoid glyphs missing in the bundled fonts', () {
      final all = [
        for (final g in guides.values) ...[
          ...g.steps,
          ...g.tips,
          ...g.mistakes,
        ],
      ];
      for (final text in all) {
        expect(text.contains('→'), isFalse, reason: text);
      }
    });
  });

  group('video links', () {
    test('normalizeVideoUrl completes and validates links', () {
      expect(normalizeVideoUrl(null), isNull);
      expect(normalizeVideoUrl('  '), isNull);
      expect(normalizeVideoUrl('youtu.be/abc'), 'https://youtu.be/abc');
      expect(
        normalizeVideoUrl(' https://www.youtube.com/watch?v=x '),
        'https://www.youtube.com/watch?v=x',
      );
      for (final bad in ['abc', 'ftp://x.de/a', 'https://exa mple.com']) {
        expect(() => normalizeVideoUrl(bad), throwsFormatException);
      }
    });

    test('youtubeSearchUri searches for the correct execution', () {
      final uri = youtubeSearchUri('Bankdrücken');
      expect(uri.host, 'www.youtube.com');
      expect(uri.path, '/results');
      expect(
        uri.queryParameters['search_query'],
        'Bankdrücken richtige Ausführung',
      );
    });
  });
}
