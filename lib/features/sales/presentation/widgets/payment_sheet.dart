import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/money/money.dart';
import '../../../../core/settings/settings_keys.dart';
import '../../../../core/settings/settings_providers.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/money_text.dart';
import '../../../../core/widgets/supervisor_pin_dialog.dart';
import '../../../customers/domain/models/customer_models.dart';
import '../../../shifts/data/shift_providers.dart';
import '../../data/sales_providers.dart';
import '../../domain/errors/sales_exceptions.dart';
import '../../domain/models/invoice_with_details.dart';
import '../../domain/services/invoice_service.dart';
import 'checkout_customer_picker.dart';
import 'sale_success_dialog.dart';
import 'sales_error_dialog.dart';

enum SalePaymentMode {
  cash,
  credit,
  split,
}

class _PaymentSuccessResult {
  const _PaymentSuccessResult({
    required this.invoiceDetails,
    required this.tenderedPiasters,
  });

  final InvoiceWithDetails invoiceDetails;
  final int tenderedPiasters;
}

class PaymentSheet extends ConsumerStatefulWidget {
  const PaymentSheet({super.key});

  static Future<void> show(BuildContext context) async {
    final result = await showAppSheet<_PaymentSuccessResult>(
      context: context,
      builder: (_) => const PaymentSheet(),
    );

    if (result != null && context.mounted) {
      final container = ProviderScope.containerOf(context, listen: false);
      final receiptService = container.read(receiptServiceProvider);

      await SaleSuccessDialog.show(
        context,
        invoiceDetails: result.invoiceDetails,
        tenderedPiasters: result.tenderedPiasters,
        onNewSale: () {},
        onPrintReceipt: () {
          receiptService.shareReceipt(
            details: result.invoiceDetails,
            tenderedPiasters: result.tenderedPiasters,
          );
        },
      );
    }
  }

  @override
  ConsumerState<PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends ConsumerState<PaymentSheet> {
  SalePaymentMode _mode = SalePaymentMode.cash;
  final _tenderedController = TextEditingController();
  CustomerWithBalance? _selectedCustomer;
  bool _isProcessing = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final cartState = ref.read(cartNotifierProvider);
    final totalPounds = cartState.totals.total.pounds;
    final remainingPiasters = cartState.totals.total.remainingPiasters;
    final totalFormatted = remainingPiasters > 0
        ? '$totalPounds.${remainingPiasters.toString().padLeft(2, '0')}'
        : '$totalPounds';
    _tenderedController.text = totalFormatted;
  }

  @override
  void dispose() {
    _tenderedController.dispose();
    super.dispose();
  }

  int get _tenderedPiasters {
    final text = _tenderedController.text.trim();
    if (text.isEmpty) return 0;
    final val = double.tryParse(text) ?? 0.0;
    return (val * 100).round();
  }

  List<int> _generateQuickChips(int totalPiasters) {
    final chips = <int>[totalPiasters];
    final totalEgp = (totalPiasters / 100).ceil();

    final denominations = [5, 10, 20, 50, 100, 200];
    for (final denom in denominations) {
      if (denom > totalEgp) {
        final candidate = denom * 100;
        if (!chips.contains(candidate)) {
          chips.add(candidate);
        }
      } else {
        final nextMultiple = ((totalEgp / denom).ceil()) * denom * 100;
        if (nextMultiple > totalPiasters && !chips.contains(nextMultiple)) {
          chips.add(nextMultiple);
        }
      }
    }

    chips.sort();
    return chips.take(5).toList();
  }

  Future<void> _processPayment() async {
    if (_isProcessing) return;
    final cartState = ref.read(cartNotifierProvider);

    if (_mode == SalePaymentMode.credit || _mode == SalePaymentMode.split) {
      if (_selectedCustomer == null) {
        setState(() {
          _errorMessage = 'يجب اختيار عميل للبيع الآجل أو الجزئي';
        });
        return;
      }
    }

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      final shiftService = ref.read(shiftServiceProvider);
      final activeShift = await shiftService.getCurrentShift();
      if (activeShift == null) {
        throw const BusinessRuleException(
          key: 'no_open_shift',
          message: 'لا توجد وردية مفتوحة حالياً',
        );
      }

      final currentUser = ref.read(currentUserProvider);
      final userId = currentUser?.id ?? 1;

      final int paidAmountPiasters;
      if (_mode == SalePaymentMode.cash) {
        paidAmountPiasters = _tenderedPiasters;
      } else if (_mode == SalePaymentMode.credit) {
        paidAmountPiasters = 0;
      } else {
        // Split
        paidAmountPiasters = _tenderedPiasters;
      }

      final totalPiasters = cartState.totals.total.piasters;
      final creditAmountPiasters = totalPiasters > paidAmountPiasters
          ? totalPiasters - paidAmountPiasters
          : 0;

      bool creditOverrideApproved = false;
      int? approverId;

      // Credit limit policy check before creating sale
      if (creditAmountPiasters > 0 &&
          _selectedCustomer != null &&
          _selectedCustomer!.customer.creditLimit != null) {
        final limit = Money(_selectedCustomer!.customer.creditLimit!);
        final newBalance =
            _selectedCustomer!.balance + Money(creditAmountPiasters);

        if (newBalance > limit) {
          final settingsRepo = ref.read(settingsRepositoryProvider);
          final policy = settingsRepo.getString(
            SettingsKeys.creditLimitPolicy,
            defaultValue: 'off',
          );

          if (policy == 'warn') {
            if (!mounted) return;
            final confirmed = await ConfirmDialog.show(
              context,
              title: 'تنبيه: تجاوز الحد الائتماني',
              message:
                  'الرصيد بعد هذه الفاتورة سيكون ${newBalance.format()}، متجاوزاً الحد الائتماني (${limit.format()}) بمقدار ${(newBalance - limit).format()}.\n\nهل تريد المتابعة وإتمام الفاتورة؟',
              confirmLabel: 'متابعة وإتمام',
              cancelLabel: 'إلغاء',
              isDestructive: false,
            );
            if (confirmed != true) {
              if (mounted) setState(() => _isProcessing = false);
              return;
            }
            creditOverrideApproved = true;
          } else if (policy == 'block') {
            final isSupervisor = currentUser != null &&
                (currentUser.role == UserRole.owner.value ||
                    currentUser.role == UserRole.manager.value);

            if (isSupervisor) {
              if (!mounted) return;
              final confirmed = await ConfirmDialog.show(
                context,
                title: 'تجاوز الحد الائتماني (صلاحية مدير)',
                message:
                    'العميل سيتجاوز الحد الائتماني المسموح به (${limit.format()}).\nالرصيد بعد الفاتورة: ${newBalance.format()}.\n\nبصفتك مديراً، هل توافق على تجاوز الحد وإتمام الفاتورة؟',
                confirmLabel: 'موافقة وإتمام',
                cancelLabel: 'إلغاء',
                isDestructive: false,
              );
              if (confirmed != true) {
                if (mounted) setState(() => _isProcessing = false);
                return;
              }
              creditOverrideApproved = true;
              approverId = currentUser.id;
            } else {
              // Cashier needs supervisor PIN prompt
              if (!mounted) return;
              final supervisor = await SupervisorPinDialog.show(
                context,
                title: 'مطلوب إذن المدير لتجاوز الحد',
                message:
                    'العميل سيتجاوز الحد الائتماني (${limit.format()}). يرجى إدخال الرقم السري للمدير للموافقة على الفاتورة.',
              );
              if (supervisor == null) {
                if (mounted) setState(() => _isProcessing = false);
                return;
              }
              creditOverrideApproved = true;
              approverId = supervisor.id;
            }
          }
        }
      }

      final invoiceService = ref.read(invoiceServiceProvider);
      final invoiceDetails = await invoiceService.createSale(
        CreateSaleParams(
          cart: cartState.cart,
          userId: userId,
          shiftId: activeShift.id,
          paidAmountPiasters: paidAmountPiasters,
          customerId: _selectedCustomer?.customer.id,
          creditOverrideApproved: creditOverrideApproved,
          approverId: approverId,
        ),
      );

      // Immediately clear the cart in state as soon as the sale is committed to DB
      ref.read(cartNotifierProvider.notifier).clearCart();

      if (mounted) {
        // Pop the payment sheet returning success result to show dialog on parent context
        Navigator.of(context).pop(
          _PaymentSuccessResult(
            invoiceDetails: invoiceDetails,
            tenderedPiasters: _mode == SalePaymentMode.cash ? _tenderedPiasters : paidAmountPiasters,
          ),
        );
      }
    } on InsufficientStockException catch (e) {
      if (mounted) {
        await SalesErrorDialog.showInsufficientStock(context, e);
      }
    } on ClockTamperedException catch (e) {
      if (mounted) {
        await SalesErrorDialog.showClockTampered(context, e);
      }
    } on CreditLimitExceededException catch (e) {
      if (mounted) {
        await SalesErrorDialog.showCreditLimitExceeded(context, e);
      }
    } on AppException catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.message);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'حدث خطأ غير متوقع: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cartState = ref.watch(cartNotifierProvider);
    final totalPiasters = cartState.totals.total.piasters;
    final settingsRepo = ref.watch(settingsRepositoryProvider);
    final creditSalesEnabled =
        settingsRepo.getBool(SettingsKeys.creditSalesEnabled, defaultValue: true);

    final tendered = _tenderedPiasters;
    final changePiasters = tendered > totalPiasters ? tendered - totalPiasters : 0;
    final creditRemainingPiasters =
        tendered < totalPiasters ? totalPiasters - tendered : 0;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'إتمام الدفع',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: BrandColors.ink,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Total amount card
            Container(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
              decoration: BoxDecoration(
                color: BrandColors.paper,
                borderRadius: BorderRadius.circular(BrandRadii.input),
                border: Border.all(color: BrandColors.outlineVariant),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'المبلغ الإجمالي',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: BrandColors.ink,
                    ),
                  ),
                  MoneyText(
                    piasters: totalPiasters,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: BrandColors.primary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Exact cash one-tap action (when cash mode)
            if (_mode == SalePaymentMode.cash) ...[
              SizedBox(
                height: 48,
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: BrandColors.primaryContainer,
                    foregroundColor: BrandColors.onPrimaryContainer,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(BrandRadii.button),
                    ),
                  ),
                  onPressed: _isProcessing
                      ? null
                      : () {
                          final totalPounds = cartState.totals.total.pounds;
                          final rem = cartState.totals.total.remainingPiasters;
                          _tenderedController.text = rem > 0
                              ? '$totalPounds.${rem.toString().padLeft(2, '0')}'
                              : '$totalPounds';
                          _processPayment();
                        },
                  icon: const Icon(Icons.flash_on, size: 20),
                  label: Text(
                    'دفع نقداً بالظبط (${Money(totalPiasters).format()})',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],

            // Payment mode selector (if credit allowed)
            if (creditSalesEnabled) ...[
              SegmentedButton<SalePaymentMode>(
                segments: const [
                  ButtonSegment(
                    value: SalePaymentMode.cash,
                    label: Text('نقدًا'),
                    icon: Icon(Icons.payments_outlined),
                  ),
                  ButtonSegment(
                    value: SalePaymentMode.credit,
                    label: Text('آجل'),
                    icon: Icon(Icons.credit_card_outlined),
                  ),
                  ButtonSegment(
                    value: SalePaymentMode.split,
                    label: Text('جزئي'),
                    icon: Icon(Icons.call_split_outlined),
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: (selected) {
                  setState(() {
                    _mode = selected.first;
                    if (_mode == SalePaymentMode.credit) {
                      _tenderedController.text = '0';
                    } else if (_mode == SalePaymentMode.cash) {
                      final totalPounds = cartState.totals.total.pounds;
                      final remainingPiasters = cartState.totals.total.remainingPiasters;
                      _tenderedController.text = remainingPiasters > 0
                          ? '$totalPounds.${remainingPiasters.toString().padLeft(2, '0')}'
                          : '$totalPounds';
                    }
                  });
                },
              ),
              const SizedBox(height: 14),
            ],

            // Customer selector if credit or split
            if (_mode == SalePaymentMode.credit || _mode == SalePaymentMode.split) ...[
              CheckoutCustomerPicker(
                selectedCustomer: _selectedCustomer,
                onCustomerChanged: (cust) => setState(() => _selectedCustomer = cust),
                requestedCredit: Money(
                  _mode == SalePaymentMode.credit
                      ? totalPiasters
                      : creditRemainingPiasters,
                ),
              ),
              const SizedBox(height: 14),
            ],

            // Tendered amount (for cash or split)
            if (_mode != SalePaymentMode.credit) ...[
              const Text(
                'المبلغ المستلم من العميل (ج.م)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: BrandColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _tenderedController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: BrandColors.ink,
                ),
                decoration: InputDecoration(
                  hintText: '0.00',
                  suffixText: 'ج.م',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(BrandRadii.input),
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),

              // Quick cash chips
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _generateQuickChips(totalPiasters).map((piasters) {
                  final isExact = piasters == totalPiasters;
                  final pounds = piasters / 100;
                  final text = isExact ? 'بالضبط (${pounds.toStringAsFixed(0)})' : '${pounds.toStringAsFixed(0)} ج.م';

                  return ActionChip(
                    label: Text(text),
                    backgroundColor: isExact ? BrandColors.primaryContainer : BrandColors.paper,
                    labelStyle: TextStyle(
                      fontWeight: isExact ? FontWeight.bold : FontWeight.w600,
                      color: isExact ? BrandColors.onPrimaryContainer : BrandColors.ink,
                      fontSize: 12,
                    ),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        final p = piasters / 100;
                        _tenderedController.text = piasters % 100 == 0
                            ? p.toStringAsFixed(0)
                            : p.toStringAsFixed(2);
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),

              // Change / Remaining indicator
              if (_mode == SalePaymentMode.cash) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: changePiasters > 0
                        ? BrandColors.successContainer
                        : BrandColors.paper,
                    borderRadius: BorderRadius.circular(BrandRadii.input),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'الباقي للعميل',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: changePiasters > 0
                              ? BrandColors.onSuccessContainer
                              : BrandColors.onSurfaceVariant,
                        ),
                      ),
                      MoneyText(
                        piasters: changePiasters,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: changePiasters > 0
                              ? BrandColors.success
                              : BrandColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (_mode == SalePaymentMode.split) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: BrandColors.brandAmber.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(BrandRadii.input),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'المتبقي آجل على العميل',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: BrandColors.ink,
                        ),
                      ),
                      MoneyText(
                        piasters: creditRemainingPiasters,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: BrandColors.brandAmber,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],

            // Error display
            if (_errorMessage != null) ...[
              const SizedBox(height: 10),
              Text(
                _errorMessage!,
                style: const TextStyle(
                  color: BrandColors.error,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ],
            const SizedBox(height: 20),

            // Pay CTA Button
            SizedBox(
              height: 52,
              child: AppButton(
                text: _mode == SalePaymentMode.credit
                    ? 'تسجيل كفاتورة آجلة (${Money(totalPiasters).format()})'
                    : 'تأكيد ودفع ${Money(_mode == SalePaymentMode.split ? tendered : totalPiasters).format()}',
                isLoading: _isProcessing,
                onPressed: _processPayment,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
