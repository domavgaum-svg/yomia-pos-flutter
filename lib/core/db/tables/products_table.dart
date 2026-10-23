import 'package:drift/drift.dart';
import '../converters/utc_epoch_converter.dart';
import 'categories_table.dart';
import 'units_table.dart';

class Products extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  TextColumn get name => text()();
  TextColumn get nameSearch => text()();
  IntColumn get categoryId =>
      integer().nullable().references(Categories, #id)();
  IntColumn get unitId => integer().references(Units, #id)();
  IntColumn get costPrice =>
      integer().customConstraint('NOT NULL DEFAULT 0 CHECK (cost_price >= 0)')();
  IntColumn get sellPrice =>
      integer().customConstraint('NOT NULL CHECK (sell_price >= 0)')();
  IntColumn get wholesalePrice => integer().nullable().customConstraint(
      'NULL CHECK (wholesale_price IS NULL OR wholesale_price >= 0)')();
  IntColumn get minStockMilli => integer().withDefault(const Constant(0))();
  BoolColumn get trackStock => boolean().withDefault(const Constant(true))();
  TextColumn get notes => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get createdAt => integer().map(const UtcEpochConverter())();
  IntColumn get updatedAt => integer().map(const UtcEpochConverter())();
}
