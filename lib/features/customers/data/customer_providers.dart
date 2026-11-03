import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/audit/audit_service.dart';
import '../../../../core/auth/permission_service.dart';
import '../../../../core/settings/settings_providers.dart';
import '../domain/models/customer_models.dart';
import '../domain/models/debts_overview_models.dart';
import '../domain/models/ledger_models.dart';
import '../domain/services/customer_service.dart';
import '../domain/services/customer_statement_pdf_service.dart';
import '../domain/services/ledger_service.dart';
import '../domain/services/payment_receipt_service.dart';
import 'customer_repository.dart';
import 'ledger_repository.dart';

final customerRepositoryProvider = Provider<CustomerRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return CustomerRepository(db: db);
});

final customerServiceProvider = Provider<CustomerService>((ref) {
  final repo = ref.watch(customerRepositoryProvider);
  final db = ref.watch(appDatabaseProvider);
  final auditService = AuditService(db: db);
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  const permService = PermissionService();

  return CustomerService(
    customerRepository: repo,
    auditService: auditService,
    settingsRepository: settingsRepo,
    permissionService: permService,
  );
});

final ledgerRepositoryProvider = Provider<LedgerRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return LedgerRepository(db: db);
});

final ledgerServiceProvider = Provider<LedgerService>((ref) {
  final repo = ref.watch(ledgerRepositoryProvider);
  final db = ref.watch(appDatabaseProvider);
  final auditService = AuditService(db: db);
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  const permService = PermissionService();

  return LedgerService(
    ledgerRepository: repo,
    auditService: auditService,
    settingsRepository: settingsRepo,
    permissionService: permService,
    db: db,
  );
});

final paymentReceiptServiceProvider = Provider<PaymentReceiptService>((ref) {
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  return PaymentReceiptService(settingsRepo: settingsRepo);
});

final customerStatementPdfServiceProvider =
    Provider<CustomerStatementPdfService>((ref) {
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  return CustomerStatementPdfService(settingsRepo: settingsRepo);
});

class CustomerFilterNotifier extends Notifier<CustomerFilter> {
  @override
  CustomerFilter build() => const CustomerFilter(onlyActive: true);

  void updateFilter(CustomerFilter Function(CustomerFilter) updater) {
    state = updater(state);
  }

  void setFilter(CustomerFilter filter) {
    state = filter;
  }

  void reset() {
    state = const CustomerFilter(onlyActive: true);
  }
}

final customerFilterProvider =
    NotifierProvider<CustomerFilterNotifier, CustomerFilter>(
  CustomerFilterNotifier.new,
);

final customersStreamProvider = StreamProvider<List<CustomerWithBalance>>((ref) {
  final repo = ref.watch(customerRepositoryProvider);
  final filter = ref.watch(customerFilterProvider);
  return repo.watchCustomersWithBalance(filter);
});

final customerDetailProvider =
    FutureProvider.family<CustomerWithBalance?, int>((ref, customerId) async {
  final repo = ref.watch(customerRepositoryProvider);
  return repo.getCustomerWithBalance(customerId);
});

final customerAgingProvider =
    FutureProvider.family<CustomerAging, int>((ref, customerId) async {
  final service = ref.watch(ledgerServiceProvider);
  return service.getAging(customerId);
});

final customerStatementProvider =
    FutureProvider.family<CustomerStatement, int>((ref, customerId) async {
  final service = ref.watch(ledgerServiceProvider);
  return service.getStatement(customerId: customerId);
});

class StatementQuery {
  const StatementQuery({
    required this.customerId,
    this.fromDate,
    this.toDate,
  });

  final int customerId;
  final DateTime? fromDate;
  final DateTime? toDate;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StatementQuery &&
          other.customerId == customerId &&
          other.fromDate == fromDate &&
          other.toDate == toDate;

  @override
  int get hashCode => Object.hash(customerId, fromDate, toDate);
}

final customerFilteredStatementProvider =
    FutureProvider.family<CustomerStatement, StatementQuery>((ref, query) async {
  final service = ref.watch(ledgerServiceProvider);
  return service.getStatement(
    customerId: query.customerId,
    fromDate: query.fromDate,
    toDate: query.toDate,
  );
});

final debtsOverviewProvider = FutureProvider<DebtsOverviewData>((ref) async {
  final service = ref.watch(ledgerServiceProvider);
  return service.getDebtsOverview();
});
