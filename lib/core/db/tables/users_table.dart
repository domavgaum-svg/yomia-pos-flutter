import 'package:drift/drift.dart';
import '../converters/utc_epoch_converter.dart';

class Users extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  TextColumn get name => text()();
  BlobColumn get pinHash => blob()();
  BlobColumn get pinSalt => blob()();
  IntColumn get pinIterations => integer()();
  TextColumn get role => text().customConstraint(
        "NOT NULL CHECK (role IN ('owner', 'manager', 'cashier'))",
      )();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get failedAttempts => integer().withDefault(const Constant(0))();
  IntColumn get lockedUntil =>
      integer().nullable().map(const UtcEpochConverter())();
  IntColumn get createdAt => integer().map(const UtcEpochConverter())();
  IntColumn get updatedAt => integer().map(const UtcEpochConverter())();
}
