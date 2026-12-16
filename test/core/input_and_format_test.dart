import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/core/utils/number_input.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('de_DE'));

  test('parseDecimalInput accepts comma and dot', () {
    expect(parseDecimalInput('62,5'), 62.5);
    expect(parseDecimalInput('62.5'), 62.5);
    expect(parseDecimalInput(' 60 '), 60);
    expect(parseDecimalInput(''), isNull);
    expect(parseDecimalInput('abc'), isNull);
    expect(parseDecimalInput('-5'), isNull);
  });

  test('parseIntInput', () {
    expect(parseIntInput('12'), 12);
    expect(parseIntInput(''), isNull);
    expect(parseIntInput('-1'), isNull);
  });

  test('formatDecimalInput uses German decimals without trailing zeros', () {
    expect(formatDecimalInput(62.5), '62,5');
    expect(formatDecimalInput(60), '60');
    expect(formatDecimalInput(1.25), '1,25');
  });

  test('formatters', () {
    expect(formatWeight(62.5), '62,5 kg');
    expect(formatSet(10, 60), '10 × 60 kg');
    expect(formatSet(15, 0), '15 Wdh.');
    expect(formatVolume(1100), '1.100 kg');
    expect(
      formatDuration(const Duration(hours: 1, minutes: 2, seconds: 3)),
      '1:02:03',
    );
    expect(formatCountdown(const Duration(seconds: 90)), '1:30');
    expect(formatCountdown(const Duration(seconds: 5)), '0:05');
    expect(formatCountdown(const Duration(seconds: -3)), '0:00');
  });

  test('formatTimeOfDay / formatClock', () {
    expect(formatTimeOfDay(0), '00:00');
    expect(formatTimeOfDay(18 * 60 + 5), '18:05');
    expect(formatClock(DateTime(2026, 12, 16, 7, 3)), '07:03');
  });

  test('count formatting uses singular for 1', () {
    expect(formatSetCount(1), '1 Satz');
    expect(formatSetCount(0), '0 Sätze');
    expect(formatExerciseCount(1), '1 Übung');
    expect(formatExerciseCount(4), '4 Übungen');
    expect(formatCount(2, 'Tag', 'Tage'), '2 Tage');
  });

  test('number, percent and calendar week formatting', () {
    expect(formatNumber(1.4), '1,4');
    expect(formatNumber(62.5, decimals: 2), '62,5');
    expect(formatNumber(1250, decimals: 0), '1.250');
    expect(formatCalculatedWeight(79.1666), '79,2 kg');
    expect(formatPercent(0.7142), '71 %');
    expect(formatWeekOfYear(DateTime(2026, 12, 16)), 'KW 51');
    expect(formatWeekOfYear(DateTime(2027, 1, 1)), 'KW 53');
    expect(formatWeekOfYear(DateTime(2027, 1, 4)), 'KW 1');
  });
}
