import 'package:drift/drift.dart';
import '../converters/utc_epoch_converter.dart';

class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  TextColumn get name => text().unique()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get createdAt => integer().map(const UtcEpochConverter())();
  IntColumn get updatedAt => integer().map(const UtcEpochConverter())();
}
