import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/role.dart';
import '../../../core/settings/settings_keys.dart';
import '../../../core/settings/settings_providers.dart';
import '../../../core/utils/providers.dart';
import '../../stock/data/stock_count_providers.dart';
import '../domain/models/end_of_day_models.dart';
import '../domain/models/report_models.dart';
import 'report_providers.dart';

final endOfDayChecklistProvider = FutureProvider<EndOfDayChecklistData>((ref) async {
  final db = ref.watch(appDatabaseProvider);
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  final clock = ref.watch(clockProvider);
  final reportService = ref.watch(reportServiceProvider);
  final stockCountRepo = ref.watch(stockCountRepositoryProvider);
  final currentUser = ref.watch(currentUserProvider);
  final role = currentUser != null
      ? UserRole.fromValue(currentUser.role)
      : UserRole.owner;

  // 1. Check open shifts
  final openShifts = await (db.select(db.shifts)
        ..where((s) => s.status.equals('open')))
      .get();
  final allShiftsClosed = openShifts.isEmpty;
  final openShiftsCount = openShifts.length;
  final activeShiftId = openShifts.isNotEmpty ? openShifts.first.id : null;

  // 2. Check stock count
  final lastCountDate = await stockCountRepo.getLastConfirmedCountDate();
  final now = clock.now();
  final isStockCountDoneToday = lastCountDate != null &&
      lastCountDate.year == now.year &&
      lastCountDate.month == now.month &&
      lastCountDate.day == now.day;

  // 3. Check backup
  final lastBackupStr = settingsRepo.getString(SettingsKeys.lastBackupAt);
  final lastBackupDate = DateTime.tryParse(lastBackupStr);
  final isBackupDoneToday = lastBackupDate != null &&
      lastBackupDate.year == now.year &&
      lastBackupDate.month == now.month &&
      lastBackupDate.day == now.day;

  // 4. Day summary
  final dayReport = await reportService.getDayReportData(
    periodType: ReportPeriodType.today,
    userRole: role,
  );

  return EndOfDayChecklistData(
    allShiftsClosed: allShiftsClosed,
    openShiftsCount: openShiftsCount,
    activeShiftId: activeShiftId,
    isStockCountDoneToday: isStockCountDoneToday,
    lastStockCountDate: lastCountDate,
    isBackupDoneToday: isBackupDoneToday,
    lastBackupDate: lastBackupDate,
    dayReport: dayReport,
  );
});
