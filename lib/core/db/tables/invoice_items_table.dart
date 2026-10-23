import 'package:drift/drift.dart';
import 'invoices_table.dart';
import 'product_packages_table.dart';
import 'products_table.dart';

class InvoiceItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get invoiceId => integer().references(Invoices, #id)();
  IntColumn get productId => integer().references(Products, #id)();
  IntColumn get packageId =>
      integer().nullable().references(ProductPackages, #id)();
  TextColumn get productName => text()();
  TextColumn get barcode => text().nullable()();
  TextColumn get unitName => text()();
  IntColumn get qtyMilli =>
      integer().customConstraint('NOT NULL CHECK (qty_milli > 0)')();
  IntColumn get baseQtyMilli =>
      integer().customConstraint('NOT NULL CHECK (base_qty_milli > 0)')();
  IntColumn get unitPrice =>
      integer().customConstraint('NOT NULL CHECK (unit_price >= 0)')();
  IntColumn get unitCost =>
      integer().customConstraint('NOT NULL CHECK (unit_cost >= 0)')();
  IntColumn get lineDiscount =>
      integer().customConstraint('NOT NULL DEFAULT 0 CHECK (line_discount >= 0)')();
  IntColumn get lineTotal =>
      integer().customConstraint('NOT NULL CHECK (line_total >= 0)')();
}
