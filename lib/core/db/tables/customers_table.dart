import 'package:drift/drift.dart';
import '../converters/utc_epoch_converter.dart';

class Customers extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()();
  TextColumn get address => text().nullable()();
  IntColumn get creditLimit => integer().nullable()();
  TextColumn get notes => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get createdAt => integer().map(const UtcEpochConverter())();
  IntColumn get updatedAt => integer().map(const UtcEpochConverter())();
}
