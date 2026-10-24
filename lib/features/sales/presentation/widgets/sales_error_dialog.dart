import 'package:flutter/material.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../domain/errors/sales_exceptions.dart';

class SalesErrorDialog {
  SalesErrorDialog._();

  static Future<void> showInsufficientStock(
    BuildContext context,
    InsufficientStockException exception,
  ) {
    return showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.inventory_2_outlined, color: BrandColors.error),
            SizedBox(width: 8),
            Text('الكمية غير متاحة بالمخزن'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'المنتجات التالية ليس بها رصيد كافٍ بالمخزن، وإعدادات النظام لا تسمح بالبيع بالسالب:',
              style: TextStyle(
                fontSize: 13,
                color: BrandColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            ...exception.items.map((item) {
              final avail = (item.availableMilli / 1000).toStringAsFixed(1);
              final req = (item.requestedMilli / 1000).toStringAsFixed(1);
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      item.productName,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'المتاح: $avail / المطلوب: $req',
                      style: const TextStyle(
                        color: BrandColors.error,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: BrandColors.primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('حسناً'),
          ),
        ],
      ),
    );
  }

  static Future<void> showClockTampered(
    BuildContext context,
    ClockTamperedException exception,
  ) {
    return showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.access_time_filled, color: BrandColors.error),
            SizedBox(width: 8),
            Text('خطأ في وقت وتاريخ الجهاز'),
          ],
        ),
        content: const Text(
          'وقت وتاريخ الهاتف يسبق وقت آخر فاتورة مسجلة بما يزيد عن 5 دقائق.\n\n'
          'يُرجى ضبط وقت وتاريخ الهاتف تلقائيًا عبر إعدادات الهاتف أولاً لحماية تسلسل المعاملات.',
          style: TextStyle(fontSize: 14, color: BrandColors.ink),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: BrandColors.primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('حسناً، فهمت'),
          ),
        ],
      ),
    );
  }

  static Future<void> showCreditLimitExceeded(
    BuildContext context,
    CreditLimitExceededException exception,
  ) {
    return showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: BrandColors.brandAmber),
            SizedBox(width: 8),
            Text('تجاوز حد الائتمان'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'رصيد هذا العميل بالإضافة للمبلغ الآجل الجديد يتجاوز حد الائتمان المسموح به له.',
              style: TextStyle(fontSize: 13, color: BrandColors.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            _infoRow('الرصيد الحالي:', exception.currentBalance.format()),
            const SizedBox(height: 4),
            _infoRow('حد الائتمان:', exception.creditLimit.format()),
            const SizedBox(height: 4),
            _infoRow('المبلغ الآجل الجديد:', exception.requestedCredit.format()),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: BrandColors.primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('حسناً'),
          ),
        ],
      ),
    );
  }

  static Widget _infoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 13)),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
      ],
    );
  }
}
