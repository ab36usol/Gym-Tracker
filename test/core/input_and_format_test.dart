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
}
