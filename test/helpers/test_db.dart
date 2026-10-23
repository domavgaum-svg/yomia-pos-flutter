import 'package:drift/native.dart';
import 'package:kashir_pos/core/db/app_database.dart';

class TestDb {
  TestDb._();

  /// Creates an in-memory database instance with foreign keys enabled and seed data populated.
  static AppDatabase create() {
    return AppDatabase(NativeDatabase.memory());
  }
}
