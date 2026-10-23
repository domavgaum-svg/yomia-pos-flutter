import 'package:drift/drift.dart';

class Counters extends Table {
  TextColumn get name => text()();
  IntColumn get value => integer()();

  @override
  Set<Column<Object>>? get primaryKey => {name};
}
