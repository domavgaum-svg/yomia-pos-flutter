import 'package:drift/drift.dart';
import '../converters/utc_epoch_converter.dart';
import 'product_packages_table.dart';
import 'products_table.dart';
import 'suppliers_table.dart';
import 'users_table.dart';

class StockReceipts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  TextColumn get number => text().unique()();
  IntColumn get supplierId =>
      integer().nullable().references(Suppliers, #id)();
  IntColumn get userId => integer().references(Users, #id)();
  TextColumn get note => text().nullable()();
  IntColumn get totalCost => integer()();
  IntColumn get createdAt => integer().map(const UtcEpochConverter())();
}

class StockReceiptItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get receiptId => integer().references(StockReceipts, #id)();
  IntColumn get productId => integer().references(Products, #id)();
  IntColumn get packageId =>
      integer().nullable().references(ProductPackages, #id)();
  IntColumn get qtyMilli =>
      integer().customConstraint('NOT NULL CHECK (qty_milli > 0)')();
  IntColumn get baseQtyMilli =>
      integer().customConstraint('NOT NULL CHECK (base_qty_milli > 0)')();
  IntColumn get unitCost =>
      integer().customConstraint('NOT NULL CHECK (unit_cost >= 0)')();
  IntColumn get lineTotal =>
      integer().customConstraint('NOT NULL CHECK (line_total >= 0)')();
}
