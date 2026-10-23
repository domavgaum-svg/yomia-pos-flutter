import 'package:drift/drift.dart';
import '../converters/utc_epoch_converter.dart';
import 'users_table.dart';

class AuditLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get userId =>
      integer().nullable().references(Users, #id)();
  TextColumn get action => text()();
  TextColumn get entity => text().nullable()();
  IntColumn get entityId => integer().nullable()();
  TextColumn get details => text().nullable()();
  IntColumn get createdAt => integer().map(const UtcEpochConverter())();
}
