import 'package:flutter/foundation.dart';

import '../../../../core/money/money.dart';
import 'report_models.dart';

@immutable
class EndOfDayChecklistData {
  const EndOfDayChecklistData({
    required this.allShiftsClosed,
    required this.openShiftsCount,
    this.activeShiftId,
    required this.isStockCountDoneToday,
    this.lastStockCountDate,
    required this.isBackupDoneToday,
    this.lastBackupDate,
    required this.dayReport,
  });

  final bool allShiftsClosed;
  final int openShiftsCount;
  final int? activeShiftId;
  final bool isStockCountDoneToday;
  final DateTime? lastStockCountDate;
  final bool isBackupDoneToday;
  final DateTime? lastBackupDate;
  final DayReportData dayReport;

  Money get totalCashDifference {
    final diff = dayReport.shifts.fold(
      0,
      (sum, s) => sum + (s.difference?.piasters ?? 0),
    );
    return Money(diff);
  }

  /// Whether the core mandatory closing tasks are complete (all shifts closed + backup taken)
  bool get isReadyToCloseDay => allShiftsClosed && isBackupDoneToday;
}
