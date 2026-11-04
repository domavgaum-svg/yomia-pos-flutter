import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/auth_providers.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/settings/settings_keys.dart';
import '../../../../core/settings/settings_providers.dart';
import '../../../../core/utils/providers.dart';
import '../domain/models/exceptions_report_models.dart';
import '../domain/models/report_models.dart';
import '../domain/models/wholesale_report_models.dart';
import '../domain/services/report_pdf_service.dart';
import '../domain/services/report_service.dart';
import 'report_repository.dart';

final reportRepositoryProvider = Provider<ReportRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return ReportRepository(db: db);
});

final reportServiceProvider = Provider<ReportService>((ref) {
  final reportRepo = ref.watch(reportRepositoryProvider);
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  final clock = ref.watch(clockProvider);
  return ReportService(
    reportRepo: reportRepo,
    settingsRepo: settingsRepo,
    clock: clock,
  );
});

class SelectedReportPeriodTypeNotifier extends Notifier<ReportPeriodType> {
  @override
  ReportPeriodType build() => ReportPeriodType.today;

  void setType(ReportPeriodType type) {
    state = type;
  }
}

final selectedReportPeriodTypeProvider =
    NotifierProvider<SelectedReportPeriodTypeNotifier, ReportPeriodType>(
  SelectedReportPeriodTypeNotifier.new,
);

final dashboardMetricsProvider = FutureProvider<DashboardMetrics>((ref) async {
  final reportService = ref.watch(reportServiceProvider);
  final periodType = ref.watch(selectedReportPeriodTypeProvider);
  final currentUser = ref.watch(currentUserProvider);
  final role = currentUser != null
      ? UserRole.fromValue(currentUser.role)
      : UserRole.owner;

  return reportService.getDashboardMetrics(
    periodType: periodType,
    userRole: role,
  );
});

final hourlySalesSeriesProvider =
    FutureProvider<List<SalesSeriesPoint>>((ref) async {
  final reportService = ref.watch(reportServiceProvider);
  final periodType = ref.watch(selectedReportPeriodTypeProvider);
  return reportService.getHourlySalesSeries(periodType: periodType);
});

final salesChartSeriesProvider =
    FutureProvider<List<SalesSeriesPoint>>((ref) async {
  final reportService = ref.watch(reportServiceProvider);
  final periodType = ref.watch(selectedReportPeriodTypeProvider);
  if (periodType == ReportPeriodType.today ||
      periodType == ReportPeriodType.yesterday) {
    return reportService.getHourlySalesSeries(periodType: periodType);
  } else {
    return reportService.getDailySalesSeries(periodType: periodType);
  }
});

final isBackupDueProvider = Provider<bool>((ref) {
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  final clock = ref.watch(clockProvider);
  final lastBackupStr = settingsRepo.getString(SettingsKeys.lastBackupAt);
  if (lastBackupStr.isEmpty) {
    return true; // Never backed up
  }
  final lastBackup = DateTime.tryParse(lastBackupStr);
  if (lastBackup == null) return true;
  return clock.now().difference(lastBackup).inDays >= 3;
});

final topProductsProvider =
    FutureProvider<List<TopProductMetric>>((ref) async {
  final reportService = ref.watch(reportServiceProvider);
  final periodType = ref.watch(selectedReportPeriodTypeProvider);
  return reportService.getTopProducts(periodType: periodType, limit: 10);
});

final shiftsInPeriodProvider =
    FutureProvider<List<ShiftReportItem>>((ref) async {
  final reportService = ref.watch(reportServiceProvider);
  final periodType = ref.watch(selectedReportPeriodTypeProvider);
  return reportService.getShiftsInPeriod(periodType: periodType);
});

final reportPdfServiceProvider = Provider<ReportPdfService>((ref) {
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  return ReportPdfService(settingsRepo: settingsRepo);
});

final shiftZReportDataProvider =
    FutureProvider.family<ZReportData, int>((ref, shiftId) async {
  final reportService = ref.watch(reportServiceProvider);
  return reportService.getShiftReportData(shiftId);
});

final dayReportDataProvider = FutureProvider<DayReportData>((ref) async {
  final reportService = ref.watch(reportServiceProvider);
  final periodType = ref.watch(selectedReportPeriodTypeProvider);
  final currentUser = ref.watch(currentUserProvider);
  final role = currentUser != null
      ? UserRole.fromValue(currentUser.role)
      : UserRole.owner;

  return reportService.getDayReportData(
    periodType: periodType,
    userRole: role,
  );
});

class WholesaleReportPeriodNotifier extends Notifier<ReportPeriodType> {
  @override
  ReportPeriodType build() => ReportPeriodType.thisMonth;

  void setType(ReportPeriodType type) {
    state = type;
  }
}

final wholesaleReportPeriodProvider =
    NotifierProvider<WholesaleReportPeriodNotifier, ReportPeriodType>(
  WholesaleReportPeriodNotifier.new,
);

final wholesaleReportsDataProvider =
    FutureProvider<WholesaleReportsData>((ref) async {
  final reportService = ref.watch(reportServiceProvider);
  final periodType = ref.watch(wholesaleReportPeriodProvider);
  final currentUser = ref.watch(currentUserProvider);
  final role = currentUser != null
      ? UserRole.fromValue(currentUser.role)
      : UserRole.owner;

  final period = reportService.resolvePeriod(periodType);

  return reportService.getWholesaleReportsData(
    period: period,
    userRole: role,
  );
});

final exceptionsReportProvider = FutureProvider<ExceptionsReportData>((ref) async {
  final repo = ref.watch(reportRepositoryProvider);
  return repo.getExceptionsReport();
});



