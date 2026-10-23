import 'package:drift/drift.dart';
import '../converters/utc_epoch_converter.dart';
import 'customers_table.dart';
import 'invoices_table.dart';
import 'shifts_table.dart';
import 'users_table.dart';

class CustomerLedger extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get customerId => integer().references(Customers, #id)();
  TextColumn get type => text().customConstraint(
        "NOT NULL CHECK (type IN ('opening_balance', 'invoice', 'return', 'payment', 'adjustment', 'void'))",
      )();
  IntColumn get amount =>
      integer().customConstraint('NOT NULL CHECK (amount != 0)')();
  IntColumn get invoiceId =>
      integer().nullable().references(Invoices, #id)();
  IntColumn get shiftId =>
      integer().nullable().references(Shifts, #id)();
  TextColumn get paymentMethod => text().nullable()();
  TextColumn get note => text().nullable()();
  IntColumn get userId => integer().references(Users, #id)();
  IntColumn get createdAt => integer().map(const UtcEpochConverter())();

  @override
  List<String> get customConstraints => [
        "CHECK (type != 'payment' OR (amount < 0 AND shift_id IS NOT NULL))",
        "CHECK (type != 'invoice' OR amount > 0)",
        "CHECK (type != 'return' OR amount < 0)",
      ];
}
