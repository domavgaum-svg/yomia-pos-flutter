import '../../../../core/db/app_database.dart';

class InvoiceWithDetails {
  const InvoiceWithDetails({
    required this.invoice,
    required this.items,
    this.customer,
    this.cashier,
  });

  final Invoice invoice;
  final List<InvoiceItem> items;
  final Customer? customer;
  final User? cashier;

  int get id => invoice.id;
  String get uuid => invoice.uuid;
  String get number => invoice.number;
  String get type => invoice.type;
  String get status => invoice.status;
  int get total => invoice.total;
  int get paidAmount => invoice.paidAmount;
  int get creditAmount => invoice.creditAmount;
  int get changeAmount => paidAmount > total ? paidAmount - total : 0;
  DateTime get createdAt => invoice.createdAt;
}
