import 'package:intl/intl.dart';

/// Named date range presets used by the admin reports.
enum DateRangePreset { today, thisWeek, thisMonth, thisYear, allTime, custom }

extension DateRangePresetLabel on DateRangePreset {
  String get label => switch (this) {
        DateRangePreset.today => 'Today',
        DateRangePreset.thisWeek => 'This Week',
        DateRangePreset.thisMonth => 'This Month',
        DateRangePreset.thisYear => 'This Year',
        DateRangePreset.allTime => 'All Time',
        DateRangePreset.custom => 'Custom Range',
      };
}

/// An inclusive `[start, end]` window over calendar days.
///
/// `start` is snapped to 00:00:00.000 and `end` to 23:59:59.999, so
/// `contains` behaves the way a shopkeeper expects: "this month" includes
/// a sale made at 11:58 pm on the last day.
class DateRange {
  final DateTime start;
  final DateTime end;

  const DateRange(this.start, this.end);

  factory DateRange.days(DateTime from, DateTime to) => DateRange(
        AppDateUtils.startOfDay(from),
        AppDateUtils.endOfDay(to),
      );

  bool contains(DateTime moment) =>
      !moment.isBefore(start) && !moment.isAfter(end);

  int get dayCount => end.difference(start).inDays + 1;

  String get label {
    if (AppDateUtils.isSameDay(start, end)) {
      return AppDateUtils.formatDate(start);
    }
    return '${AppDateUtils.formatDate(start)} – '
        '${AppDateUtils.formatDate(end)}';
  }

  @override
  bool operator ==(Object other) =>
      other is DateRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);
}

/// Date helpers shared by reports, dashboards and receipts.
class AppDateUtils {
  AppDateUtils._();

  static final DateFormat _date = DateFormat('dd MMM yyyy');
  static final DateFormat _dateTime = DateFormat('dd MMM yyyy, hh:mm a');
  static final DateFormat _time = DateFormat('hh:mm a');
  static final DateFormat _shortDate = DateFormat('dd/MM/yy');
  static final DateFormat _dayMonth = DateFormat('dd MMM');
  static final DateFormat _monthYear = DateFormat('MMM yyyy');
  static final DateFormat _weekday = DateFormat('EEE');
  static final DateFormat _fileStamp = DateFormat('yyyy-MM-dd_HHmmss');

  static String formatDate(DateTime d) => _date.format(d);
  static String formatDateTime(DateTime d) => _dateTime.format(d);
  static String formatTime(DateTime d) => _time.format(d);
  static String formatShort(DateTime d) => _shortDate.format(d);
  static String formatDayMonth(DateTime d) => _dayMonth.format(d);
  static String formatMonthYear(DateTime d) => _monthYear.format(d);
  static String formatWeekday(DateTime d) => _weekday.format(d);

  /// Safe for use inside a Windows filename (no `:` or `/`).
  static String fileStamp(DateTime d) => _fileStamp.format(d);

  static DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime endOfDay(DateTime d) =>
      DateTime(d.year, d.month, d.day, 23, 59, 59, 999);

  /// Week starts on Monday, matching Indian retail convention.
  static DateTime startOfWeek(DateTime d) =>
      startOfDay(d.subtract(Duration(days: d.weekday - 1)));

  static DateTime startOfMonth(DateTime d) => DateTime(d.year, d.month, 1);

  static DateTime endOfMonth(DateTime d) =>
      DateTime(d.year, d.month + 1, 0, 23, 59, 59, 999);

  static DateTime startOfYear(DateTime d) => DateTime(d.year, 1, 1);

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static bool isToday(DateTime d) => isSameDay(d, DateTime.now());

  /// Resolves a preset into a concrete range.
  ///
  /// [DateRangePreset.custom] has no intrinsic bounds, so callers must
  /// supply [custom]; if they do not it falls back to today.
  static DateRange resolve(DateRangePreset preset, {DateRange? custom}) {
    final now = DateTime.now();
    return switch (preset) {
      DateRangePreset.today => DateRange(startOfDay(now), endOfDay(now)),
      DateRangePreset.thisWeek => DateRange(startOfWeek(now), endOfDay(now)),
      DateRangePreset.thisMonth => DateRange(startOfMonth(now), endOfDay(now)),
      DateRangePreset.thisYear => DateRange(startOfYear(now), endOfDay(now)),
      DateRangePreset.allTime =>
        DateRange(DateTime(2000), endOfDay(now)),
      DateRangePreset.custom =>
        custom ?? DateRange(startOfDay(now), endOfDay(now)),
    };
  }

  /// The last [count] days ending today, oldest first. Used for the
  /// dashboard activity chart.
  static List<DateTime> lastDays(int count) {
    final today = startOfDay(DateTime.now());
    return List.generate(
      count,
      (i) => today.subtract(Duration(days: count - 1 - i)),
    );
  }

  /// "2 hours ago", "Yesterday" — for recent-activity lists.
  static String relative(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24 && isToday(d)) {
      return '${diff.inHours} hr${diff.inHours == 1 ? '' : 's'} ago';
    }
    if (isSameDay(d, DateTime.now().subtract(const Duration(days: 1)))) {
      return 'Yesterday';
    }
    if (diff.inDays < 7) return '${diff.inDays} days ago';
    return formatDate(d);
  }
}
