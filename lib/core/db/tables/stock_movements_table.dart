import 'package:drift/drift.dart';
import '../converters/utc_epoch_converter.dart';
import 'products_table.dart';
import 'users_table.dart';

class StockMovements extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  IntColumn get productId => integer().references(Products, #id)();
  IntColumn get qtyMilli =>
      integer().customConstraint('NOT NULL CHECK (qty_milli != 0)')();
  TextColumn get type => text().customConstraint(
        "NOT NULL CHECK (type IN ('opening', 'purchase', 'sale', 'sale_return', 'purchase_return', 'count_adjustment', 'damage', 'manual_adjustment', 'void_reversal'))",
      )();
  TextColumn get refType => text().nullable()();
  IntColumn get refId => integer().nullable()();
  IntColumn get unitCost => integer().nullable()();
  TextColumn get note => text().nullable()();
  IntColumn get userId => integer().references(Users, #id)();
  IntColumn get createdAt => integer().map(const UtcEpochConverter())();
}
