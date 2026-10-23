import 'package:drift/drift.dart';
import '../converters/utc_epoch_converter.dart';
import 'customers_table.dart';
import 'shifts_table.dart';
import 'users_table.dart';

class Invoices extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  TextColumn get number => text().unique()();
  TextColumn get type => text().customConstraint(
        "NOT NULL CHECK (type IN ('sale', 'return'))",
      )();
  IntColumn get originalInvoiceId =>
      integer().nullable().references(Invoices, #id)();
  IntColumn get shiftId => integer().references(Shifts, #id)();
  @ReferenceName('createdInvoices')
  IntColumn get userId => integer().references(Users, #id)();
  IntColumn get customerId =>
      integer().nullable().references(Customers, #id)();
  TextColumn get status => text().customConstraint(
        "NOT NULL DEFAULT 'completed' CHECK (status IN ('completed', 'voided'))",
      )();
  IntColumn get subtotal => integer()();
  IntColumn get discountAmount =>
      integer().withDefault(const Constant(0))();
  IntColumn get taxAmount =>
      integer().withDefault(const Constant(0))();
  IntColumn get total =>
      integer().customConstraint('NOT NULL CHECK (total >= 0)')();
  IntColumn get paidAmount =>
      integer().customConstraint('NOT NULL CHECK (paid_amount >= 0)')();
  TextColumn get paymentMethod => text().customConstraint(
        "NOT NULL DEFAULT 'cash' CHECK (payment_method IN ('cash'))",
      )();
  IntColumn get creditAmount =>
      integer().customConstraint('NOT NULL CHECK (credit_amount >= 0)')();
  TextColumn get note => text().nullable()();
  IntColumn get createdAt => integer().map(const UtcEpochConverter())();
  IntColumn get voidedAt =>
      integer().nullable().map(const UtcEpochConverter())();
  @ReferenceName('voidedInvoices')
  IntColumn get voidedBy =>
      integer().nullable().references(Users, #id)();
  TextColumn get voidReason => text().nullable()();

  @override
  List<String> get customConstraints => [
        'CHECK (credit_amount = total - paid_amount)',
        'CHECK (credit_amount = 0 OR customer_id IS NOT NULL)',
        "CHECK (type != 'return' OR original_invoice_id IS NOT NULL)",
      ];
}
