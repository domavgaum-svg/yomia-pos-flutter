import '../models/report_models.dart';

/// Helper for resolving business day boundaries and report periods according to
/// docs/03_BUSINESS_RULES.md §12.
class ReportPeriodHelper {
  const ReportPeriodHelper({
    this.businessDayStartHour = 0,
  }) : assert(
          businessDayStartHour >= 0 && businessDayStartHour <= 23,
          'businessDayStartHour must be between 0 and 23',
        );

  final int businessDayStartHour;

  /// Returns the effective business date for a given [timestamp].
  ///
  /// If the timestamp's hour is before [businessDayStartHour], the timestamp belongs
  /// to the previous calendar day's business shift.
  DateTime getBusinessDate(DateTime timestamp) {
    final local = timestamp.toLocal();
    if (local.hour < businessDayStartHour) {
      final prev = local.subtract(const Duration(days: 1));
      return DateTime(prev.year, prev.month, prev.day);
    }
    return DateTime(local.year, local.month, local.day);
  }

  /// Calculates the [BusinessPeriod] for a specified [type] evaluated at [now].
  BusinessPeriod resolvePeriod(
    ReportPeriodType type, {
    required DateTime now,
    DateTime? customStart,
    DateTime? customEnd,
  }) {
    final localNow = now.toLocal();
    final businessDate = getBusinessDate(localNow);

    switch (type) {
      case ReportPeriodType.today:
        final start = DateTime(
          businessDate.year,
          businessDate.month,
          businessDate.day,
          businessDayStartHour,
        );
        final end = start.add(const Duration(days: 1));
        return BusinessPeriod(
          start: start.toUtc(),
          end: end.toUtc(),
          type: type,
          label: 'اليوم',
        );

      case ReportPeriodType.yesterday:
        final yesterdayDate = businessDate.subtract(const Duration(days: 1));
        final start = DateTime(
          yesterdayDate.year,
          yesterdayDate.month,
          yesterdayDate.day,
          businessDayStartHour,
        );
        final end = start.add(const Duration(days: 1));
        return BusinessPeriod(
          start: start.toUtc(),
          end: end.toUtc(),
          type: type,
          label: 'أمس',
        );

      case ReportPeriodType.thisWeek:
        // In Egypt, the work week begins on Saturday (DateTime.saturday = 6)
        final daysSinceSaturday = (businessDate.weekday % 7 + 1) % 7;
        final saturday = businessDate.subtract(Duration(days: daysSinceSaturday));
        final start = DateTime(
          saturday.year,
          saturday.month,
          saturday.day,
          businessDayStartHour,
        );
        final end = start.add(const Duration(days: 7));
        return BusinessPeriod(
          start: start.toUtc(),
          end: end.toUtc(),
          type: type,
          label: 'هذا الأسبوع',
        );

      case ReportPeriodType.thisMonth:
        final start = DateTime(
          businessDate.year,
          businessDate.month,
          1,
          businessDayStartHour,
        );
        final nextMonth = DateTime(
          businessDate.year,
          businessDate.month + 1,
          1,
          businessDayStartHour,
        );
        return BusinessPeriod(
          start: start.toUtc(),
          end: nextMonth.toUtc(),
          type: type,
          label: 'هذا الشهر',
        );

      case ReportPeriodType.custom:
        final start = customStart?.toUtc() ?? localNow.toUtc();
        final end = customEnd?.toUtc() ?? start.add(const Duration(days: 1));
        return BusinessPeriod(
          start: start,
          end: end,
          type: type,
          label: 'فترة مخصصة',
        );
    }
  }
}
