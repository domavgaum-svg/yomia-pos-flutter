import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../data/customer_providers.dart';
import '../../domain/models/customer_models.dart';
import 'customer_form_sheet.dart';
import 'customer_payment_sheet.dart';

class CustomerDetailSheet extends ConsumerStatefulWidget {
  const CustomerDetailSheet({
    super.key,
    required this.initialCustomer,
  });

  final CustomerWithBalance initialCustomer;

  static Future<void> show(
    BuildContext context, {
    required CustomerWithBalance customer,
  }) {
    return showAppSheet<void>(
      context: context,
      fullHeight: true,
      builder: (_) => CustomerDetailSheet(initialCustomer: customer),
    );
  }

  @override
  ConsumerState<CustomerDetailSheet> createState() => _CustomerDetailSheetState();
}

class _CustomerDetailSheetState extends ConsumerState<CustomerDetailSheet> {
  late CustomerWithBalance _customer;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _customer = widget.initialCustomer;
  }

  Future<void> _refresh() async {
    final updated = await ref
        .read(customerRepositoryProvider)
        .getCustomerWithBalance(_customer.id);
    if (updated != null && mounted) {
      setState(() => _customer = updated);
    }
  }

  Future<void> _toggleActive() async {
    final currentUser = ref.read(currentUserProvider);
    if (currentUser == null) return;

    final targetActive = !_customer.isActive;

    if (!targetActive && !_customer.balance.isZero) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('تعذر إيقاف العميل'),
          content: Text(
            'لا يمكن إيقاف عميل لديه رصيد غير مسوّى (${_customer.balance.format()}).\nيرجى تسوية الحساب بالكامل أولاً.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('حسناً'),
            ),
          ],
        ),
      );
      return;
    }

    final confirmed = await ConfirmDialog.show(
      context,
      title: targetActive ? 'تنشيط العميل' : 'إيقاف العميل',
      message: targetActive
          ? 'هل تريد إعادة تنشيط العميل "${_customer.name}"؟'
          : 'هل أنت متأكد من إيقاف العميل "${_customer.name}"؟ لن يمكن فتح فواتير جديدة له.',
      confirmLabel: targetActive ? 'تنشيط' : 'إيقاف',
      isDestructive: !targetActive,
    );

    if (confirmed != true) return;

    setState(() => _isLoading = true);

    try {
      await ref.read(customerServiceProvider).setCustomerActive(
            _customer.id,
            targetActive,
            operator: currentUser,
          );
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              targetActive ? 'تم تنشيط العميل بنجاح' : 'تم إيقاف العميل بنجاح',
            ),
            backgroundColor: BrandColors.success,
          ),
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: BrandColors.error),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('حدث خطأ: $e'), backgroundColor: BrandColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(currentUserProvider);
    final isManagerOrOwner = currentUser != null &&
        (UserRole.fromValue(currentUser.role) == UserRole.manager ||
            UserRole.fromValue(currentUser.role) == UserRole.owner);

    final c = _customer.customer;
    final balance = _customer.balance;
    final limit = _customer.creditLimit;
    final isOverLimit = _customer.isOverLimit;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('تفاصيل العميل', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        children: [
          // Header Card
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(BrandRadii.card),
              side: const BorderSide(color: BrandColors.outlineVariant),
            ),
            color: BrandColors.surface,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: _customer.isActive
                        ? BrandColors.primaryContainer
                        : BrandColors.outlineVariant,
                    child: Text(
                      _customer.name.trim().isNotEmpty
                          ? _customer.name.trim().characters.first
                          : 'ع',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: _customer.isActive
                            ? BrandColors.onPrimaryContainer
                            : BrandColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                _customer.name,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: BrandColors.ink,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: _customer.isActive
                                    ? BrandColors.successContainer
                                    : BrandColors.outlineVariant,
                                borderRadius:
                                    BorderRadius.circular(BrandRadii.pill),
                              ),
                              child: Text(
                                _customer.isActive ? 'نشط' : 'غير نشط',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: _customer.isActive
                                      ? BrandColors.success
                                      : BrandColors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (c.phone != null && c.phone!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(
                                Icons.phone_outlined,
                                size: 14,
                                color: BrandColors.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                c.phone!,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: BrandColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (c.address != null && c.address!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                size: 14,
                                color: BrandColors.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  c.address!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: BrandColors.onSurfaceVariant,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Big Balance Card
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(BrandRadii.card),
              side: BorderSide(
                color: balance.isPositive
                    ? BrandColors.error.withValues(alpha: 0.4)
                    : balance.isNegative
                        ? BrandColors.success.withValues(alpha: 0.4)
                        : BrandColors.outlineVariant,
                width: 1.5,
              ),
            ),
            color: balance.isPositive
                ? BrandColors.error.withValues(alpha: 0.05)
                : balance.isNegative
                    ? BrandColors.successContainer.withValues(alpha: 0.4)
                    : BrandColors.paper,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              child: Column(
                children: [
                  Text(
                    balance.isPositive
                        ? 'مستحق على العميل (مديونية)'
                        : balance.isNegative
                            ? 'رصيد دائن للعميل'
                            : 'حساب العميل مسوّى',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: balance.isPositive
                          ? BrandColors.error
                          : balance.isNegative
                              ? BrandColors.success
                              : BrandColors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    balance.isPositive
                        ? 'عليه ${balance.format()}'
                        : balance.isNegative
                            ? 'له ${balance.abs().format()}'
                            : '0.00 ج.م',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: balance.isPositive
                          ? BrandColors.error
                          : balance.isNegative
                              ? BrandColors.success
                              : BrandColors.ink,
                    ),
                  ),
                  if (limit != null) ...[
                    const SizedBox(height: 12),
                    const Divider(),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'الحد الائتماني: ${limit.format()}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: BrandColors.onSurfaceVariant,
                          ),
                        ),
                        if (isOverLimit)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: BrandColors.warningContainer,
                              borderRadius:
                                  BorderRadius.circular(BrandRadii.pill),
                              border: Border.all(
                                color: BrandColors.warning.withValues(alpha: 0.4),
                              ),
                            ),
                            child: const Text(
                              'تجاوز الحد المسموح',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: BrandColors.warning,
                              ),
                            ),
                          )
                        else if (balance.isPositive)
                          Text(
                            'المتبقي: ${(limit - balance).format()}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: BrandColors.primary,
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Prominent Pay Button when customer has debt
          if (balance.isPositive) ...[
            AppButton(
              onPressed: () async {
                await CustomerPaymentSheet.show(context, customer: _customer);
                await _refresh();
              },
              icon: Icons.payments_outlined,
              text: 'تسجيل سداد نقدية (${balance.format()})',
            ),
            const SizedBox(height: 12),
          ],

          // Action Buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final updated = await CustomerFormSheet.show(
                      context,
                      customerWithBalance: _customer,
                    );
                    if (updated != null && mounted) {
                      setState(() => _customer = updated);
                    }
                  },
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('تعديل البيانات'),
                ),
              ),
              const SizedBox(width: 12),
              if (isManagerOrOwner)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isLoading ? null : _toggleActive,
                    icon: Icon(
                      _customer.isActive
                          ? Icons.block_outlined
                          : Icons.check_circle_outline,
                      color: _customer.isActive
                          ? BrandColors.error
                          : BrandColors.success,
                    ),
                    label: Text(
                      _customer.isActive ? 'إيقاف الحساب' : 'تنشيط الحساب',
                      style: TextStyle(
                        color: _customer.isActive
                            ? BrandColors.error
                            : BrandColors.success,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          // Operational Action Shortcuts (Step 7.3, 7.4, 7.5 hooks)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(BrandRadii.card),
              side: const BorderSide(color: BrandColors.outlineVariant),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: BrandColors.primaryContainer,
                    child: Icon(Icons.payments_outlined, color: BrandColors.primary),
                  ),
                  title: const Text('تسجيل سداد دفعة (سداد مديونية)'),
                  subtitle: const Text('تسجيل تحصيل نقدي للدرج وتخفيض رصيد العميل'),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                  onTap: () async {
                    await CustomerPaymentSheet.show(context, customer: _customer);
                    await _refresh();
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: BrandColors.secondaryContainer,
                    child: Icon(Icons.receipt_long_outlined, color: BrandColors.secondary),
                  ),
                  title: const Text('كشف حساب العميل'),
                  subtitle: const Text('سجل تفصيلي بالحركات والفواتير ومشاركة PDF'),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'خاصية كشف الحساب ومشاركة PDF ستتوفر في الخطوة 7.5',
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          if (c.notes != null && c.notes!.isNotEmpty) ...[
            const SizedBox(height: 16),
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(BrandRadii.card),
                side: const BorderSide(color: BrandColors.outlineVariant),
              ),
              color: BrandColors.paper,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.notes, size: 16, color: BrandColors.onSurfaceVariant),
                        SizedBox(width: 6),
                        Text(
                          'ملاحظات:',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: BrandColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(c.notes!, style: const TextStyle(fontSize: 13)),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
