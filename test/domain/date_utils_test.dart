import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/core/date_utils.dart';

void main() {
  test('dateOnly strips the time', () {
    expect(
      dateOnly(DateTime(2026, 12, 16, 23, 59, 59)),
      DateTime(2026, 12, 16),
    );
  });

  test('nextDay handles month/year ends', () {
    expect(nextDay(DateTime(2026, 12, 31, 10)), DateTime(2027));
    expect(nextDay(DateTime(2028, 2, 28)), DateTime(2028, 2, 29));
  });

  test('startOfWeek returns Monday', () {
    expect(startOfWeek(DateTime(2026, 12, 14)), DateTime(2026, 12, 14)); // Mon
    expect(startOfWeek(DateTime(2026, 12, 16, 18)), DateTime(2026, 12, 14));
    expect(
      startOfWeek(DateTime(2026, 12, 20, 23)),
      DateTime(2026, 12, 14),
    ); // Sun
    expect(startOfWeek(DateTime(2027, 1, 1)), DateTime(2026, 12, 28));
  });

  test('isSameDay', () {
    expect(
      isSameDay(DateTime(2026, 1, 1, 1), DateTime(2026, 1, 1, 23)),
      isTrue,
    );
    expect(isSameDay(DateTime(2026, 1, 1), DateTime(2026, 1, 2)), isFalse);
  });
}
