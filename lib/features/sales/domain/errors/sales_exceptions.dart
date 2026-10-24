import '../../../../core/errors/app_exception.dart';
import '../../../../core/money/money.dart';

class ClockTamperedException extends BusinessRuleException {
  ClockTamperedException({
    required this.currentTime,
    required this.lastInvoiceAt,
  }) : super(
          key: 'clock_tampered',
          message:
              'تاريخ أو وقت الجهاز غير صحيح. تم إيقاف إصدار الفواتير لحماية تسلسل الحسابات.',
          details: {
            'currentTime': currentTime.toIso8601String(),
            'lastInvoiceAt': lastInvoiceAt.toIso8601String(),
          },
        );

  final DateTime currentTime;
  final DateTime lastInvoiceAt;
}

class InsufficientStockItem {
  const InsufficientStockItem({
    required this.productId,
    required this.productName,
    required this.availableMilli,
    required this.requestedMilli,
  });

  final int productId;
  final String productName;
  final int availableMilli;
  final int requestedMilli;
}

class InsufficientStockException extends BusinessRuleException {
  InsufficientStockException({
    required this.items,
  }) : super(
          key: 'insufficient_stock',
          message: 'الكمية المتاحة في المخزن غير كافية لبعض المنتجات.',
          details: {
            'items': items
                .map((i) => {
                      'productId': i.productId,
                      'productName': i.productName,
                      'available': i.availableMilli,
                      'requested': i.requestedMilli,
                    })
                .toList(),
          },
        );

  final List<InsufficientStockItem> items;
}

class CustomerRequiredForCreditException extends BusinessRuleException {
  CustomerRequiredForCreditException()
      : super(
          key: 'customer_required_for_credit',
          message: 'يجب اختيار عميل للبيع الآجل أو الجزئي.',
        );
}

class CreditLimitExceededException extends BusinessRuleException {
  CreditLimitExceededException({
    required this.currentBalance,
    required this.creditLimit,
    required this.requestedCredit,
  }) : super(
          key: 'credit_limit_exceeded',
          message: 'تجاوز العميل حد الائتمان المسموح به.',
          details: {
            'currentBalance': currentBalance.piasters,
            'creditLimit': creditLimit.piasters,
            'requestedCredit': requestedCredit.piasters,
          },
        );

  final Money currentBalance;
  final Money creditLimit;
  final Money requestedCredit;
}
