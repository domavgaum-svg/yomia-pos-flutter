import 'package:drift/drift.dart';
import 'products_table.dart';

class ProductPackages extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get productId => integer().references(Products, #id)();
  TextColumn get name => text()();
  IntColumn get factorMilli =>
      integer().customConstraint('NOT NULL CHECK (factor_milli > 0)')();
  IntColumn get sellPrice => integer()
      .nullable()
      .customConstraint('NULL CHECK (sell_price IS NULL OR sell_price >= 0)')();
  IntColumn get wholesalePrice => integer().nullable().customConstraint(
      'NULL CHECK (wholesale_price IS NULL OR wholesale_price >= 0)')();
  TextColumn get barcode => text().nullable().unique()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
}
