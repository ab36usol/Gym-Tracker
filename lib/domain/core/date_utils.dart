/// Local midnight of [dateTime]'s calendar day.
DateTime dateOnly(DateTime dateTime) =>
    DateTime(dateTime.year, dateTime.month, dateTime.day);

/// Local midnight of the following day (DST-safe, unlike adding 24 h).
DateTime nextDay(DateTime dateTime) =>
    DateTime(dateTime.year, dateTime.month, dateTime.day + 1);

/// Monday (local midnight) of the ISO week containing [dateTime].
DateTime startOfWeek(DateTime dateTime) => DateTime(
  dateTime.year,
  dateTime.month,
  dateTime.day - (dateTime.weekday - DateTime.monday),
);

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Whole calendar days from [a] to [b] (negative if [b] is earlier).
/// DST-safe: a 23/25 h day still counts as one day.
int daysBetween(DateTime a, DateTime b) =>
    (dateOnly(b).difference(dateOnly(a)).inHours / 24).round();
