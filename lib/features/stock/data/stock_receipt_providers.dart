import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/audit/audit_providers.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/settings/settings_providers.dart';
import '../../../../core/utils/providers.dart';
import '../domain/models/stock_receipt_models.dart';
import '../domain/services/stock_receipt_service.dart';
import 'stock_receipt_repository.dart';

final stockReceiptRepositoryProvider = Provider<StockReceiptRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final clock = ref.watch(clockProvider);
  return StockReceiptRepository(db: db, clock: clock);
});

final stockReceiptServiceProvider = Provider<StockReceiptService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final repo = ref.watch(stockReceiptRepositoryProvider);
  final counter = ref.watch(counterServiceProvider);
  final audit = ref.watch(auditServiceProvider);
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  final perms = ref.watch(permissionServiceProvider);
  final clock = ref.watch(clockProvider);

  return StockReceiptService(
    db: db,
    stockReceiptRepository: repo,
    counterService: counter,
    auditService: audit,
    settingsRepository: settingsRepo,
    permissionService: perms,
    clock: clock,
  );
});

final receiptsStreamProvider =
    StreamProvider.family<List<StockReceipt>, int?>((ref, supplierId) {
  final repo = ref.watch(stockReceiptRepositoryProvider);
  return repo.watchReceipts(supplierId: supplierId);
});

final receiptDetailFutureProvider =
    FutureProvider.family<StockReceiptWithDetails?, int>((ref, receiptId) {
  final repo = ref.watch(stockReceiptRepositoryProvider);
  return repo.getReceiptWithDetails(receiptId);
});
