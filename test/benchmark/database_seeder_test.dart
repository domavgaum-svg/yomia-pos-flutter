import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/db/seed/database_seeder.dart';

import '../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late DatabaseSeeder seeder;

  setUp(() {
    db = TestDb.create();
    seeder = DatabaseSeeder(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('DatabaseSeeder generates valid quick dataset with all entities and invariants', () async {
    const options = SeedOptions.quick();
    await seeder.seed(options);

    final products = await (db.select(db.products)).get();
    expect(products.length, greaterThanOrEqualTo(options.productsCount));

    final barcodes = await (db.select(db.productBarcodes)).get();
    expect(barcodes.length, greaterThanOrEqualTo(products.length));

    final customers = await (db.select(db.customers)).get();
    expect(customers.length, greaterThanOrEqualTo(options.customersCount));

    final invoices = await (db.select(db.invoices)).get();
    expect(invoices.length, greaterThanOrEqualTo(options.invoicesCount));

    final items = await (db.select(db.invoiceItems)).get();
    expect(items.length, greaterThanOrEqualTo(options.invoicesCount));

    final movements = await (db.select(db.stockMovements)).get();
    expect(movements.length, greaterThan(products.length));

    // Verify foreign key integrity on the seeded database
    final fkCheck = await db.customSelect('PRAGMA foreign_key_check;').get();
    expect(fkCheck, isEmpty);
  });
}
