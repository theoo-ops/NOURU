/// Small formatting helpers (kept local so no `intl` dependency is needed).
abstract final class Formatters {
  static const List<String> _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static const List<String> _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  /// 1240 -> "1,240" (rounded to a whole number).
  static String number(num value) {
    final digits = value.round().abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return value.round() < 0 ? '-$buffer' : buffer.toString();
  }

  /// 1.50 -> "1.5", 2.0 -> "2".
  static String decimal(num value, {int maxDigits = 1}) {
    final text = value.toStringAsFixed(maxDigits);
    if (!text.contains('.')) return text;
    return text.replaceFirst(RegExp(r'\.?0+$'), '');
  }

  static String weekday(DateTime date) => _weekdays[date.weekday - 1];
  static String weekdayInitial(DateTime date) => weekday(date)[0];
  static String month(DateTime date) => _months[date.month - 1];
  static String monthShort(DateTime date) => month(date).substring(0, 3);
  static String monthInitial(DateTime date) => month(date)[0];

  /// "Monday, June 15"
  static String longDate(DateTime date) =>
      '${weekday(date)}, ${month(date)} ${date.day}';

  /// "Today, June 15", "Yesterday, June 14" or "Friday, June 12".
  static String diaryDate(DateTime date, DateTime today) {
    final monthDay = '${month(date)} ${date.day}';
    final diff = daysBetween(date, today);
    if (diff == 0) return 'Today, $monthDay';
    if (diff == 1) return 'Yesterday, $monthDay';
    return '${weekday(date)}, $monthDay';
  }

  /// "7:30 AM"
  static String time(DateTime t) {
    final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final minute = t.minute.toString().padLeft(2, '0');
    return '$hour:$minute ${t.hour < 12 ? 'AM' : 'PM'}';
  }

  static String greeting(DateTime now) {
    if (now.hour < 12) return 'Good morning!';
    if (now.hour < 18) return 'Good afternoon!';
    return 'Good evening!';
  }

  /// "Jun 9–15" or "May 28 – Jun 3".
  static String dayRange(DateTime start, DateTime end) {
    if (start.month == end.month) {
      return '${monthShort(start)} ${start.day}–${end.day}';
    }
    return '${monthShort(start)} ${start.day} – ${monthShort(end)} ${end.day}';
  }

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Whole calendar days from [from] to [to] (safe across DST changes).
  static int daysBetween(DateTime from, DateTime to) {
    final a = DateTime.utc(from.year, from.month, from.day);
    final b = DateTime.utc(to.year, to.month, to.day);
    return b.difference(a).inDays;
  }
}
