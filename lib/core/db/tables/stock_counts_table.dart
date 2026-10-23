import 'package:drift/drift.dart';
import '../converters/utc_epoch_converter.dart';
import 'products_table.dart';
import 'users_table.dart';

class StockCounts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  TextColumn get number => text().unique()();
  @ReferenceName('startedStockCounts')
  IntColumn get userId => integer().references(Users, #id)();
  @ReferenceName('confirmedStockCounts')
  IntColumn get confirmedBy =>
      integer().nullable().references(Users, #id)();
  TextColumn get scope => text().customConstraint(
        "NOT NULL CHECK (scope IN ('full', 'partial'))",
      )();
  TextColumn get status => text().customConstraint(
        "NOT NULL CHECK (status IN ('draft', 'confirmed', 'cancelled'))",
      )();
  TextColumn get note => text().nullable()();
  IntColumn get startedAt => integer().map(const UtcEpochConverter())();
  IntColumn get confirmedAt =>
      integer().nullable().map(const UtcEpochConverter())();
}

class StockCountItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get countId => integer().references(StockCounts, #id)();
  IntColumn get productId => integer().references(Products, #id)();
  IntColumn get systemQtyMilli => integer()();
  IntColumn get countedQtyMilli => integer()();
  IntColumn get unitCost =>
      integer().customConstraint('NOT NULL CHECK (unit_cost >= 0)')();
  IntColumn get updatedAt => integer().map(const UtcEpochConverter())();

  @override
  List<Set<Column<Object>>>? get uniqueKeys => [
        {countId, productId},
      ];
}
