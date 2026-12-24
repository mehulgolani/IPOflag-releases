/// Days and times. IPO days are India days, whatever the phone is set to, and are kept as '2026-12-24'.
library;

/// The clock. Tests set it to a fixed moment.
DateTime Function() clock = DateTime.now;

/// The time in India, as if it were UTC, so that no other time zone can shift it.
DateTime india() => clock().toUtc().add(const Duration(minutes: 330));

String dayOf(DateTime d) => d.toIso8601String().substring(0, 10);
String today() => dayOf(india());

/// From 5 pm on the last day, bidding counts as closed.
bool tooLate() => india().hour >= 17;

/// The time until then, today.
Duration left() {
  final now = india(), end = DateTime.utc(now.year, now.month, now.day, 17);
  return end.isAfter(now) ? end.difference(now) : Duration.zero;
}

DateTime at(String d) => DateTime.parse('${d}T00:00:00Z');
int days(String from, String to) => at(to).difference(at(from)).inDays;
String plus(String d, int n) => dayOf(at(d).add(Duration(days: n)));

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _week = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
String month(String d) => _months[at(d).month - 1];
String weekday(String d) => _week[at(d).weekday - 1];
bool weekend(String d) => at(d).weekday > 5;

/// The Sunday that a week starts with
String sunday(String d) => plus(d, -(at(d).weekday % 7));

/// December 2026
String monthOf(String d) => '${const ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'][at(d).month - 1]} ${at(d).year}';

/// 24 Dec
String day(String d) => '${at(d).day} ${month(d)}';

/// 22–24 Dec, or 30 Dec–1 Jan
String span(String a, String b) => a.substring(0, 7) == b.substring(0, 7) ? '${at(a).day}–${day(b)}' : '${day(a)}–${day(b)}';

/// today, tomorrow, or Mon 28 Dec
String near(String d) => switch (days(today(), d)) {
      0 => 'today',
      1 => 'tomorrow',
      _ => '${weekday(d)} ${day(d)}',
    };

/// 5:09 pm, from the time in '2026-12-23T17:09'
String hour(String t) {
  final h = int.parse(t.substring(11, 13));
  return '${h % 12 == 0 ? 12 : h % 12}:${t.substring(14, 16)} ${h < 12 ? 'am' : 'pm'}';
}

/// 10 am or 8:30 am, from 10:00 or 08:30
String oclock(String hm) => hour('2026-01-01T$hm').replaceFirst(':00 ', ' ');

/// The time, with the day in front when that was not today.
String stamp(String t) => '${t.startsWith(today()) ? '' : '${day(t.substring(0, 10))}, '}${hour(t)}';

/// The same for a moment written in UTC, like the time of a backup.
String moment(String iso) {
  final d = DateTime.parse(iso).toUtc().add(const Duration(minutes: 330)).toIso8601String();
  return '${day(d.substring(0, 10))}, ${hour(d)}';
}
