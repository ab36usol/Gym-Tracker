import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/body/body_metrics.dart';

BodyEntry w(int month, int day, double value) => BodyEntry(
  date: DateTime(2026, month, day),
  metric: BodyMetric.weight,
  value: value,
);

void main() {
  group('parseBodyValue', () {
    test('accepts comma and dot, keeps one decimal', () {
      expect(
        (parseBodyValue('82,46', BodyMetric.weight) as BodyValueOk).value,
        82.5,
      );
      expect(
        (parseBodyValue(' 84.0 ', BodyMetric.waist) as BodyValueOk).value,
        84,
      );
    });

    test('empty means "no value"', () {
      expect(parseBodyValue('  ', BodyMetric.weight), isA<BodyValueEmpty>());
    });

    test('rejects text and implausible values', () {
      expect(parseBodyValue('abc', BodyMetric.weight), isA<BodyValueInvalid>());
      final tooLow = parseBodyValue('1', BodyMetric.bodyFat);
      expect((tooLow as BodyValueInvalid).message, '2–70 %');
      expect(parseBodyValue('820', BodyMetric.weight), isA<BodyValueInvalid>());
    });
  });

  test('bodySeries filters metric and start day, sorts by date', () {
    final entries = [
      w(12, 10, 82),
      BodyEntry(
        date: DateTime(2026, 12, 5),
        metric: BodyMetric.waist,
        value: 86,
      ),
      w(12, 1, 83),
      w(11, 1, 85),
    ];
    expect(bodySeries(entries, BodyMetric.weight, since: DateTime(2026, 12)), [
      w(12, 1, 83),
      w(12, 10, 82),
    ]);
    expect(bodySeries(entries, BodyMetric.weight), hasLength(3));
  });

  test('latestPerMetric', () {
    final latest = latestPerMetric([
      w(12, 10, 82),
      w(12, 12, 81.5),
      w(12, 1, 83),
    ]);
    expect(latest.keys, [BodyMetric.weight]);
    expect(latest[BodyMetric.weight]!.value, 81.5);
  });

  group('bodyChange', () {
    test('compares with the last value 30 days before the latest', () {
      final series = [
        w(10, 1, 86),
        w(11, 10, 84),
        w(11, 20, 83),
        w(12, 16, 81),
      ];
      final change = bodyChange(series)!;
      // 30 days before 16.12. = 16.11. → last entry on/before: 10.11.
      expect(change.since, DateTime(2026, 11, 10));
      expect(change.change, closeTo(-3, 1e-9));
    });

    test('short history: compares with the first entry', () {
      final change = bodyChange([w(12, 10, 82), w(12, 16, 81)])!;
      expect(change.since, DateTime(2026, 12, 10));
      expect(change.change, closeTo(-1, 1e-9));
    });

    test('needs two entries', () {
      expect(bodyChange([w(12, 16, 81)]), isNull);
      expect(bodyChange(const []), isNull);
    });
  });

  test('movingAverage over the last 7 days (gaps shrink the window)', () {
    final series = [
      w(12, 1, 80),
      w(12, 2, 82),
      w(12, 7, 84),
      w(12, 8, 86), // window 2.–8.: 82, 84, 86
      w(12, 20, 90), // alone in its window
    ];
    expect(movingAverage(series), [80, 81, 82, 84, 90]);
  });

  test('bodyEntriesByDay: newest day first, metrics in enum order', () {
    final days = bodyEntriesByDay([
      BodyEntry(
        date: DateTime(2026, 12, 10),
        metric: BodyMetric.waist,
        value: 86,
      ),
      w(12, 10, 82),
      w(12, 16, 81),
    ]);
    expect(days.map((d) => d.date), [
      DateTime(2026, 12, 16),
      DateTime(2026, 12, 10),
    ]);
    expect(days.last.values.keys, [BodyMetric.weight, BodyMetric.waist]);
  });

  test('daysSince counts calendar days', () {
    expect(daysSince(DateTime(2026, 3, 28), DateTime(2026, 3, 30)), 2);
  });
}
