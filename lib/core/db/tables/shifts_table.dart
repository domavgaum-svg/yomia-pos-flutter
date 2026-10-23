import 'package:drift/drift.dart';
import '../converters/utc_epoch_converter.dart';
import 'users_table.dart';

class Shifts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  TextColumn get deviceId => text()();
  @ReferenceName('openedShifts')
  IntColumn get openedBy => integer().references(Users, #id)();
  @ReferenceName('closedShifts')
  IntColumn get closedBy =>
      integer().nullable().references(Users, #id)();
  IntColumn get openedAt => integer().map(const UtcEpochConverter())();
  IntColumn get closedAt =>
      integer().nullable().map(const UtcEpochConverter())();
  IntColumn get openingCash =>
      integer().customConstraint('NOT NULL CHECK (opening_cash >= 0)')();
  IntColumn get expectedCash => integer().nullable()();
  IntColumn get countedCash => integer().nullable()();
  IntColumn get difference => integer().nullable()();
  TextColumn get status => text().customConstraint(
        "NOT NULL CHECK (status IN ('open', 'closed'))",
      )();
  TextColumn get note => text().nullable()();
}
