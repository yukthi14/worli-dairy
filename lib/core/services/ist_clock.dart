import '../models/app_settings.dart';

/// Deterministic IST (Asia/Kolkata, UTC+05:30) time utilities independent of device timezone.
class IstClock {
  IstClock._();

  static const Duration istOffset = Duration(hours: 5, minutes: 30);

  static DateTime toIst(DateTime utcOrLocal) {
    final utc = utcOrLocal.toUtc();
    return utc.add(istOffset);
  }

  static DateTime nowIst([DateTime? overrideUtc]) {
    return toIst(overrideUtc ?? DateTime.now().toUtc());
  }

  static String formatDate(DateTime istDate) {
    final y = istDate.year.toString().padLeft(4, '0');
    final m = istDate.month.toString().padLeft(2, '0');
    final d = istDate.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String todayDateStr([DateTime? overrideUtc]) =>
      formatDate(nowIst(overrideUtc));

  static String tomorrowDateStr([DateTime? overrideUtc]) =>
      formatDate(nowIst(overrideUtc).add(const Duration(days: 1)));

  static String dayAfterTomorrowDateStr([DateTime? overrideUtc]) =>
      formatDate(nowIst(overrideUtc).add(const Duration(days: 2)));

  static String addDays(String dateStr, int days) {
    final dt = DateTime.parse('${dateStr}T00:00:00Z').add(Duration(days: days));
    return formatDate(dt);
  }

  static bool isAfterCutoff(
    AppSettings settings, {
    DateTime? overrideUtc,
  }) {
    final ist = nowIst(overrideUtc);
    final nowMins = ist.hour * 60 + ist.minute;
    final cutoffMins = settings.cutoffHourIst * 60 + settings.cutoffMinuteIst;
    return nowMins >= cutoffMins;
  }

  static bool isAfterLockout(
    AppSettings settings, {
    DateTime? overrideUtc,
  }) {
    final ist = nowIst(overrideUtc);
    final nowMins = ist.hour * 60 + ist.minute;
    final lockoutMins =
        settings.lockoutHourIst * 60 + settings.lockoutMinuteIst;
    return nowMins >= lockoutMins;
  }

  static String earliestEffectiveDate(
    AppSettings settings, {
    DateTime? overrideUtc,
  }) {
    return isAfterCutoff(settings, overrideUtc: overrideUtc)
        ? dayAfterTomorrowDateStr(overrideUtc)
        : tomorrowDateStr(overrideUtc);
  }

  static bool canModifyDate(
    String targetDateStr,
    AppSettings settings, {
    DateTime? overrideUtc,
  }) {
    final earliest = earliestEffectiveDate(settings, overrideUtc: overrideUtc);
    return targetDateStr.compareTo(earliest) >= 0;
  }

  static String formatTimeLabel(int hour24, int minute) {
    final suffix = hour24 >= 12 ? 'PM' : 'AM';
    final h12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    return '$h12:${minute.toString().padLeft(2, '0')} $suffix IST';
  }
}
