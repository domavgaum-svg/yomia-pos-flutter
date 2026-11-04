import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/audit/audit_providers.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/settings/settings_providers.dart';
import '../../../../core/utils/providers.dart';
import '../domain/models/supplier_models.dart';
import '../domain/services/supplier_service.dart';
import 'supplier_repository.dart';

final supplierRepositoryProvider = Provider<SupplierRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final clock = ref.watch(clockProvider);
  return SupplierRepository(db: db, clock: clock);
});

final supplierServiceProvider = Provider<SupplierService>((ref) {
  final repo = ref.watch(supplierRepositoryProvider);
  final audit = ref.watch(auditServiceProvider);
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  final perms = ref.watch(permissionServiceProvider);

  return SupplierService(
    supplierRepository: repo,
    auditService: audit,
    settingsRepository: settingsRepo,
    permissionService: perms,
  );
});

final suppliersStreamProvider = StreamProvider<List<Supplier>>((ref) {
  final repo = ref.watch(supplierRepositoryProvider);
  return repo.watchAllSuppliers();
});

final activeSuppliersStreamProvider = StreamProvider<List<Supplier>>((ref) {
  final repo = ref.watch(supplierRepositoryProvider);
  return repo.watchAllSuppliers(activeOnly: true);
});

final suppliersWithStatsStreamProvider =
    StreamProvider<List<SupplierWithStats>>((ref) {
  final repo = ref.watch(supplierRepositoryProvider);
  return repo.watchSuppliersWithStats();
});
