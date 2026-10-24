import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:uuid/uuid.dart';

import 'converters/utc_epoch_converter.dart';
import 'tables/audit_log_table.dart';
import 'tables/cash_movements_table.dart';
import 'tables/categories_table.dart';
import 'tables/counters_table.dart';
import 'tables/customer_ledger_table.dart';
import 'tables/customers_table.dart';
import 'tables/held_carts_table.dart';
import 'tables/invoice_items_table.dart';
import 'tables/invoices_table.dart';
import 'tables/product_barcodes_table.dart';
import 'tables/product_packages_table.dart';
import 'tables/products_table.dart';
import 'tables/settings_table.dart';
import 'tables/shifts_table.dart';
import 'tables/stock_counts_table.dart';
import 'tables/stock_movements_table.dart';
import 'tables/stock_receipts_table.dart';
import 'tables/suppliers_table.dart';
import 'tables/units_table.dart';
import 'tables/users_table.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Settings,
    Counters,
    Users,
    Categories,
    Units,
    Products,
    ProductBarcodes,
    ProductPackages,
    Suppliers,
    Customers,
    Shifts,
    CashMovements,
    Invoices,
    InvoiceItems,
    CustomerLedger,
    StockMovements,
    StockReceipts,
    StockReceiptItems,
    StockCounts,
    StockCountItems,
    HeldCarts,
    AuditLogs,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? e]) : super(e ?? _openConnection());

  @override
  int get schemaVersion => 1;

  static QueryExecutor _openConnection() {
    return driftDatabase(
      name: 'kashir',
      native: const DriftNativeOptions(
        shareAcrossIsolates: true,
      ),
    );
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
        beforeOpen: (details) async {
          // Enforce foreign keys
          await customStatement('PRAGMA foreign_keys = ON;');
          // WAL mode and busy timeout for reliability
          await customStatement('PRAGMA journal_mode = WAL;');
          await customStatement('PRAGMA busy_timeout = 5000;');

          // Create partial unique index: Only one open shift per device
          await customStatement(
            "CREATE UNIQUE INDEX IF NOT EXISTS uq_one_open_shift ON shifts(device_id) WHERE status='open';",
          );

          // Indexes from docs/02
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_products_name_search ON products(name_search);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_products_category ON products(category_id);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_products_active ON products(is_active);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_shifts_opened_at ON shifts(opened_at);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_shifts_status ON shifts(status);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_cash_movements_shift ON cash_movements(shift_id);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_invoices_created_at ON invoices(created_at);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_invoices_shift ON invoices(shift_id);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_invoices_customer ON invoices(customer_id);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_invoices_type_status ON invoices(type, status, created_at);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_invoices_original ON invoices(original_invoice_id);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_invoice_items_invoice ON invoice_items(invoice_id);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_invoice_items_product ON invoice_items(product_id);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_customer_ledger_cust ON customer_ledger(customer_id, created_at);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_customer_ledger_invoice ON customer_ledger(invoice_id);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_customer_ledger_shift ON customer_ledger(shift_id);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_stock_movements_prod ON stock_movements(product_id, created_at);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_stock_movements_ref ON stock_movements(ref_type, ref_id);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_stock_movements_type ON stock_movements(type, created_at);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_audit_log_created ON audit_logs(created_at);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_audit_log_entity ON audit_logs(entity, entity_id);',
          );

          // Seed default data if database is fresh
          await _seedInitialData();
        },
      );

  Future<void> _seedInitialData() async {
    // 1. Seed standard units if empty
    final existingUnitsCount = await (select(units)..limit(1)).get();
    if (existingUnitsCount.isEmpty) {
      await batch((b) {
        b.insertAll(units, [
          const UnitsCompanion(
            name: Value('قطعة'),
            allowFraction: Value(false),
            isSystem: Value(true),
          ),
          const UnitsCompanion(
            name: Value('كيلو'),
            allowFraction: Value(true),
            isSystem: Value(true),
          ),
          const UnitsCompanion(
            name: Value('جرام'),
            allowFraction: Value(true),
            isSystem: Value(true),
          ),
          const UnitsCompanion(
            name: Value('لتر'),
            allowFraction: Value(true),
            isSystem: Value(true),
          ),
          const UnitsCompanion(
            name: Value('متر'),
            allowFraction: Value(true),
            isSystem: Value(true),
          ),
          const UnitsCompanion(
            name: Value('علبة'),
            allowFraction: Value(false),
            isSystem: Value(true),
          ),
          const UnitsCompanion(
            name: Value('كرتونة'),
            allowFraction: Value(false),
            isSystem: Value(true),
          ),
          const UnitsCompanion(
            name: Value('دستة'),
            allowFraction: Value(false),
            isSystem: Value(true),
          ),
          const UnitsCompanion(
            name: Value('كيس'),
            allowFraction: Value(false),
            isSystem: Value(true),
          ),
          const UnitsCompanion(
            name: Value('زجاجة'),
            allowFraction: Value(false),
            isSystem: Value(true),
          ),
        ]);
      });
    }

    // 2. Seed default category "عام" if empty
    final existingCatCount = await (select(categories)..limit(1)).get();
    if (existingCatCount.isEmpty) {
      final now = DateTime.now().toUtc();
      await into(categories).insert(
        CategoriesCompanion(
          uuid: Value(const Uuid().v4()),
          name: const Value('عام'),
          sortOrder: const Value(0),
          isActive: const Value(true),
          createdAt: Value(now),
          updatedAt: Value(now),
        ),
      );
    }

    // 3. Seed counters if empty
    final existingCounters = await (select(counters)..limit(1)).get();
    if (existingCounters.isEmpty) {
      await batch((b) {
        b.insertAll(counters, [
          const CountersCompanion(name: Value('invoice'), value: Value(0)),
          const CountersCompanion(name: Value('return'), value: Value(0)),
          const CountersCompanion(name: Value('receipt'), value: Value(0)),
          const CountersCompanion(name: Value('count'), value: Value(0)),
        ]);
      });
    }

    // 4. Seed schema_frozen = 1 (Schema frozen at v1 / v0.1.0-pilot1)
    final existingFrozen = await (select(settings)..where((s) => s.key.equals('schema_frozen'))).get();
    if (existingFrozen.isEmpty) {
      final now = DateTime.now().toUtc();
      await into(settings).insert(
        SettingsCompanion(
          key: const Value('schema_frozen'),
          value: const Value('1'),
          updatedAt: Value(now),
        ),
      );
    }
  }
}
