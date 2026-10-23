import 'package:drift/drift.dart';
import '../converters/utc_epoch_converter.dart';
import 'shifts_table.dart';
import 'users_table.dart';

class CashMovements extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  IntColumn get shiftId => integer().references(Shifts, #id)();
  TextColumn get type => text().customConstraint(
        "NOT NULL CHECK (type IN ('expense', 'withdrawal', 'deposit', 'supplier_payment'))",
      )();
  IntColumn get amount =>
      integer().customConstraint('NOT NULL CHECK (amount > 0)')();
  TextColumn get reason =>
      text().customConstraint('NOT NULL CHECK (length(trim(reason)) > 0)')();
  IntColumn get userId => integer().references(Users, #id)();
  IntColumn get createdAt => integer().map(const UtcEpochConverter())();
}
