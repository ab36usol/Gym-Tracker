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
