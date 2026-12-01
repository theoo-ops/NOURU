/// Calendar helpers. Dates are "YYYY-MM-DD" strings in the user's local
/// calendar (the phone's timezone); arithmetic is done in UTC so daylight
/// saving never shifts a day.
library;

final _dateRe = RegExp(r'^(\d{4})-(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])$');

String _two(int n) => n.toString().padLeft(2, '0');

/// Local calendar date of [time] (defaults to now) as YYYY-MM-DD.
String dateKey([DateTime? time]) {
  final t = (time ?? DateTime.now()).toLocal();
  return '${t.year.toString().padLeft(4, '0')}-${_two(t.month)}-${_two(t.day)}';
}

/// True for a real calendar date ("2026-02-30" is rejected).
bool isValidDateKey(Object? value) {
  if (value is! String) return false;
  final m = _dateRe.firstMatch(value);
  if (m == null) return false;
  final d = DateTime.utc(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  return _utcKey(d) == value;
}

String _utcKey(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';

DateTime _parse(String date) {
  if (!isValidDateKey(date)) throw ArgumentError.value(date, 'date', 'Invalid YYYY-MM-DD date');
  return DateTime.utc(int.parse(date.substring(0, 4)), int.parse(date.substring(5, 7)), int.parse(date.substring(8, 10)));
}

String addDays(String date, int days) => _utcKey(_parse(date).add(Duration(days: days)));

int daysBetween(String a, String b) => _parse(b).difference(_parse(a)).inDays;

/// Inclusive list of dates from [start] to [end].
List<String> dateRange(String start, String end) =>
    [for (var i = 0; i <= daysBetween(start, end); i++) addDays(start, i)];

String monthKey(String date) => date.substring(0, 7);

/// Full years between [birthDate] and [onDate].
int ageOn(String birthDate, String onDate) {
  final b = _parse(birthDate);
  final o = _parse(onDate);
  var age = o.year - b.year;
  if (o.month < b.month || (o.month == b.month && o.day < b.day)) age -= 1;
  return age;
}

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']; // DateTime.weekday 1..7
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String weekdayLabel(String date) => _weekdays[_parse(date).weekday - 1];

String monthLabel(String date) => _months[int.parse(date.substring(5, 7)) - 1];

/// Validates a user-chosen log date: at most 366 days back, 1 day ahead.
String checkLogDate(String? date, {DateTime? now}) {
  final today = dateKey(now);
  if (date == null) return today;
  if (!isValidDateKey(date)) throw ArgumentError.value(date, 'date', 'Use YYYY-MM-DD');
  if (date.compareTo(addDays(today, 1)) > 0) throw ArgumentError.value(date, 'date', 'Date is in the future');
  if (date.compareTo(addDays(today, -366)) < 0) throw ArgumentError.value(date, 'date', 'Date is too far back');
  return date;
}
