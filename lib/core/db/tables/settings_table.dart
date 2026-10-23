import 'package:drift/drift.dart';
import '../converters/utc_epoch_converter.dart';

class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  IntColumn get updatedAt => integer().map(const UtcEpochConverter())();

  @override
  Set<Column<Object>>? get primaryKey => {key};
}
