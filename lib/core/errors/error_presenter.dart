import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';
import 'app_exception.dart';

class ErrorPresenter {
  ErrorPresenter._();

  static String toUserMessage(BuildContext context, Object error) {
    if (error is AppException) {
      return switch (error.key) {
        'no_open_shift' => 'لا توجد وردية مفتوحة — يجب فتح وردية أولاً للقيام بهذه العملية.',
        'shift_already_open' => 'توجد وردية مفتوحة بالفعل على هذا الجهاز.',
        'insufficient_stock' => 'الكمية المطلوبة غير متوفرة في المخزن.',
        'credit_limit_exceeded' => 'تم تجاوز الحد الائتماني المسموح به للعميل.',
        'not_found' => 'العنصر المطلوب غير موجود.',
        'permission_denied' => 'ليس لديك الصلاحية للقيام بهذا الإجراء.',
        'invalid_pin' => 'الرقم السري غير صحيح.',
        'account_locked' => 'تم قفل الحساب مؤقتاً بسبب تكرار المحاولات الخاطئة.',
        'invalid_input' => 'البيانات المدخلة غير صحيحة.',
        'duplicate_barcode' => 'الباركود مسجل بالفعل لمنتج آخر.',
        _ => error.message.isNotEmpty ? error.message : 'حدث خطأ في النظام (${error.key})',
      };
    }

    return 'حدث خطأ غير متوقع. يرجى المحاولة مرة أخرى.';
  }

  static void showErrorSnackBar(
    BuildContext context,
    Object error, {
    VoidCallback? onRetry,
  }) {
    final message = toUserMessage(context, error);

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 15,
            color: Colors.white,
          ),
        ),
        backgroundColor: AppColors.danger,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        action: onRetry != null
            ? SnackBarAction(
                label: 'إعادة المحاولة',
                textColor: Colors.white,
                onPressed: onRetry,
              )
            : null,
      ),
    );
  }

  static Future<void> showErrorDialog(
    BuildContext context,
    Object error, {
    String title = 'تنبيه',
  }) {
    final message = toUserMessage(context, error);

    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Row(
          children: [
            const Icon(Icons.error_outline, color: AppColors.danger, size: 28),
            const SizedBox(width: 8),
            Text(
              title,
              style: const TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Text(
          message,
          style: const TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 16,
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'حسناً',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
