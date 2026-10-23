import 'package:drift/drift.dart';
import '../converters/utc_epoch_converter.dart';
import 'products_table.dart';

class ProductBarcodes extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get productId => integer().references(Products, #id)();
  TextColumn get barcode => text().unique()();
  BoolColumn get isPrimary => boolean().withDefault(const Constant(false))();
  BoolColumn get isInternal => boolean().withDefault(const Constant(false))();
  IntColumn get createdAt => integer().map(const UtcEpochConverter())();
}
