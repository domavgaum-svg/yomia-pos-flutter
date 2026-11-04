import 'package:meta/meta.dart';
import '../../../../core/money/money.dart';

@immutable
class VoidedInvoiceSummary {
  const VoidedInvoiceSummary({
    required this.id,
    required this.number,
    required this.total,
    required this.createdAt,
    required this.voidedAt,
    required this.cashierName,
    required this.voidedByName,
    required this.voidReason,
  });

  final int id;
  final String number;
  final Money total;
  final DateTime createdAt;
  final DateTime voidedAt;
  final String cashierName;
  final String voidedByName;
  final String? voidReason;
}

@immutable
class ReturnedInvoiceSummary {
  const ReturnedInvoiceSummary({
    required this.id,
    required this.number,
    required this.originalNumber,
    required this.totalRefund,
    required this.createdAt,
    required this.cashierName,
    required this.note,
  });

  final int id;
  final String number;
  final String? originalNumber;
  final Money totalRefund;
  final DateTime createdAt;
  final String cashierName;
  final String? note;
}

@immutable
class DiscountedInvoiceSummary {
  const DiscountedInvoiceSummary({
    required this.id,
    required this.number,
    required this.subtotal,
    required this.discountAmount,
    required this.total,
    required this.createdAt,
    required this.cashierName,
  });

  final int id;
  final String number;
  final Money subtotal;
  final Money discountAmount;
  final Money total;
  final DateTime createdAt;
  final String cashierName;

  double get discountPercent =>
      subtotal.piasters > 0 ? (discountAmount.piasters / subtotal.piasters) * 100 : 0.0;
}

@immutable
class ShiftDifferenceSummary {
  const ShiftDifferenceSummary({
    required this.id,
    required this.openedByName,
    required this.closedByName,
    required this.openedAt,
    required this.closedAt,
    required this.expectedCash,
    required this.countedCash,
    required this.difference,
  });

  final int id;
  final String openedByName;
  final String? closedByName;
  final DateTime openedAt;
  final DateTime? closedAt;
  final Money expectedCash;
  final Money countedCash;
  final Money difference;

  bool get isShortage => difference.piasters < 0;
  bool get isSurplus => difference.piasters > 0;
}

@immutable
class ExceptionsReportData {
  const ExceptionsReportData({
    required this.voidedInvoices,
    required this.returnedInvoices,
    required this.discountedInvoices,
    required this.shiftsWithDifference,
  });

  final List<VoidedInvoiceSummary> voidedInvoices;
  final List<ReturnedInvoiceSummary> returnedInvoices;
  final List<DiscountedInvoiceSummary> discountedInvoices;
  final List<ShiftDifferenceSummary> shiftsWithDifference;

  int get totalExceptionsCount =>
      voidedInvoices.length +
      returnedInvoices.length +
      discountedInvoices.length +
      shiftsWithDifference.length;
}
