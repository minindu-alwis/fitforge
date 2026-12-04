import 'package:intl/intl.dart';

import '../models/enums.dart';

class Fmt {
  Fmt._();

  static final _day = DateFormat('EEE d MMM');
  static final _dayYear = DateFormat('d MMM yyyy');
  static final _time = DateFormat('HH:mm');
  static final _number = NumberFormat.decimalPattern();

  static String day(DateTime d) => _day.format(d.toLocal());
  static String dayYear(DateTime d) => _dayYear.format(d.toLocal());
  static String time(DateTime d) => _time.format(d.toLocal());
  static String number(num n) => _number.format(n);

  static String relativeDay(DateTime d, {DateTime? now}) {
    final today = dateOnly(now ?? DateTime.now());
    final day = dateOnly(d.toLocal());
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    if (diff > 1 && diff < 7) return DateFormat('EEEE').format(day);
    return dayYear(d);
  }

  static String duration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    if (h > 0) return '${h}h ${m}m';
    return '${d.inMinutes}m';
  }

  /// mm:ss, or h:mm:ss for longer durations.
  static String clock(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  /// A weight stored in kg, shown in the user's unit, e.g. "62.5 kg" or "137.8 lb".
  static String weight(double kg, WeightUnit unit, {bool withUnit = true}) {
    final v = unit.fromKg(kg);
    final text = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
    return withUnit ? '$text ${unit.label}' : text;
  }

  /// Large volumes: "12,450 kg" or "12.4 t".
  static String volume(double kg, WeightUnit unit) {
    final v = unit.fromKg(kg);
    if (unit == WeightUnit.kg && v >= 10000) return '${(v / 1000).toStringAsFixed(1)} t';
    return '${_number.format(v.round())} ${unit.label}';
  }

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Monday 00:00 of the week containing [d] (local time).
  static DateTime startOfWeek(DateTime d) {
    final local = d.toLocal();
    return dateOnly(local).subtract(Duration(days: local.weekday - DateTime.monday));
  }

  static String greeting([DateTime? now]) {
    final h = (now ?? DateTime.now()).hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }
}
