import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/money_text.dart';
import '../../data/sales_providers.dart';
import '../../domain/models/invoice_with_details.dart';
import '../../domain/services/invoice_service.dart';

class VoidInvoiceDialog extends ConsumerStatefulWidget {
  const VoidInvoiceDialog({
    required this.details,
    required this.onSuccess,
    super.key,
  });

  final InvoiceWithDetails details;
  final VoidCallback onSuccess;

  @override
  ConsumerState<VoidInvoiceDialog> createState() => _VoidInvoiceDialogState();
}

class _VoidInvoiceDialogState extends ConsumerState<VoidInvoiceDialog> {
  final _reasonController = TextEditingController();
  final _pinController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _reasonController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _handleConfirm() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final currentUser = ref.read(currentUserProvider);
      if (currentUser == null) {
        throw const NotFoundException(
          entity: 'user',
          message: 'المستخدم غير موجود',
        );
      }

      final currentRole = UserRole.fromValue(currentUser.role);
      int? approverId;

      // If user is cashier, verify supervisor PIN
      if (currentRole == UserRole.cashier) {
        final authService = ref.read(authServiceProvider);
        final supervisor = await authService.verifySupervisorPin(_pinController.text.trim());
        if (supervisor == null) {
          setState(() {
            _isLoading = false;
            _errorMessage = 'رقم PIN غير صحيح أو ليس لديه صلاحية المدير';
          });
          return;
        }
        approverId = supervisor.id;
      }

      final invoiceService = ref.read(invoiceServiceProvider);
      await invoiceService.voidInvoice(
        VoidInvoiceParams(
          invoiceId: widget.details.invoice.id,
          userId: currentUser.id,
          approverId: approverId,
          reason: _reasonController.text.trim(),
        ),
      );

      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onSuccess();
    } on AppException catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'حدث خطأ غير متوقع أثناء إلغاء الفاتورة: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(currentUserProvider);
    final isCashier = currentUser?.role == 'cashier';
    final invoice = widget.details.invoice;

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.card),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Title & Icon
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: BrandColors.error.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.warning_amber_rounded,
                          color: BrandColors.error,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'تأكيد إلغاء الفاتورة',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: BrandColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Warning note
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: BrandColors.paper,
                      borderRadius: BorderRadius.circular(BrandRadii.button),
                      border: Border.all(color: BrandColors.outlineVariant),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'رقم الفاتورة:',
                              style: TextStyle(fontSize: 13, color: BrandColors.onSurfaceVariant),
                            ),
                            Text(
                              invoice.number,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'إجمالي القيمة:',
                              style: TextStyle(fontSize: 13, color: BrandColors.onSurfaceVariant),
                            ),
                            MoneyText(
                              piasters: invoice.total,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: BrandColors.error,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'سيتم إلغاء الفاتورة بالكامل، وإعادة الأصناف إلى المخزن، وتحديث حسابات الوردية والعميل.',
                    style: TextStyle(
                      fontSize: 12,
                      color: BrandColors.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Manager PIN requirement for Cashier
                  if (isCashier) ...[
                    TextFormField(
                      controller: _pinController,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      decoration: InputDecoration(
                        labelText: 'رقم PIN للمدير للموافقة *',
                        hintText: 'أدخل PIN للمدير',
                        prefixIcon: const Icon(Icons.lock_person_outlined),
                        counterText: '',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(BrandRadii.button),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'يجب إدخال PIN المدير للموافقة على الإلغاء';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Mandatory Reason Field
                  TextFormField(
                    controller: _reasonController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'سبب الإلغاء (إجباري) *',
                      hintText: 'اكتب سبب إلغاء الفاتورة...',
                      prefixIcon: const Icon(Icons.edit_note_rounded),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(BrandRadii.button),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'يرجى كتابة سبب الإلغاء';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),

                  // Error message banner
                  if (_errorMessage != null)
                    Container(
                      padding: const EdgeInsets.all(8),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: BrandColors.error.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(BrandRadii.button),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(fontSize: 12, color: BrandColors.error),
                      ),
                    ),

                  // Action Buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(BrandRadii.button),
                            ),
                          ),
                          child: const Text('تراجع'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AppButton(
                          text: 'تأكيد الإلغاء',
                          variant: AppButtonVariant.danger,
                          isLoading: _isLoading,
                          onPressed: _handleConfirm,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
