import 'package:drift/drift.dart';
import '../converters/utc_epoch_converter.dart';
import 'users_table.dart';

class HeldCarts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  IntColumn get userId => integer().references(Users, #id)();
  TextColumn get name => text().nullable()();
  TextColumn get payload => text()();
  IntColumn get createdAt => integer().map(const UtcEpochConverter())();
}
