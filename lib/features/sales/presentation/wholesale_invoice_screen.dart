import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/brand_tokens.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/role.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/money/money.dart';
import '../../../core/quantity/qty.dart';
import '../../../core/settings/settings_keys.dart';
import '../../../core/settings/settings_providers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/supervisor_pin_dialog.dart';
import '../../catalog/data/catalog_providers.dart';
import '../../catalog/presentation/widgets/barcode_scanner_widget.dart';
import '../../catalog/presentation/widgets/hardware_scanner_listener.dart';
import '../../customers/domain/models/customer_models.dart';
import '../../shifts/data/shift_providers.dart';
import '../data/cart_state.dart';
import '../data/sales_providers.dart';
import '../domain/errors/sales_exceptions.dart';
import '../domain/models/cart_line.dart';
import '../domain/services/invoice_service.dart';
import 'widgets/cart_discount_sheet.dart';
import 'widgets/checkout_customer_picker.dart';
import 'widgets/edit_line_price_dialog.dart';
import 'widgets/payment_sheet.dart';
import 'widgets/product_search_sheet.dart';
import 'widgets/quick_add_product_sheet.dart';
import 'widgets/sales_error_dialog.dart';
import 'widgets/wholesale_invoice_success_dialog.dart';
import 'widgets/wholesale_unit_package_picker_sheet.dart';

/// Wholesale Invoice Screen (Screen S6 per `docs/04` and `docs/07 §8.3`).
///
/// Features:
/// - Customer-first workflow with live balance and credit limit checks.
/// - Search-driven product and package addition.
/// - Table-like line items with package selector, quantity stepper, and editable unit price/discount.
/// - Notes, subtotal, invoice discount, and payment types (Cash, Credit, Partial).
/// - Live previous & new balance projection.
/// - Instant A4 PDF invoice preview, printing, and WhatsApp sharing.
class WholesaleInvoiceScreen extends ConsumerStatefulWidget {
  const WholesaleInvoiceScreen({super.key});

  @override
  ConsumerState<WholesaleInvoiceScreen> createState() => _WholesaleInvoiceScreenState();
}

class _WholesaleInvoiceScreenState extends ConsumerState<WholesaleInvoiceScreen> {
  CustomerWithBalance? _selectedCustomer;
  SalePaymentMode _paymentMode = SalePaymentMode.cash;
  final _paidAmountController = TextEditingController();
  final _notesController = TextEditingController();

  bool _isProcessing = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    // Default price tier for wholesale screen is wholesale
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(cartNotifierProvider.notifier).setPriceTier('wholesale');
    });
  }

  @override
  void dispose() {
    _paidAmountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Money get _paidAmount {
    if (_paymentMode == SalePaymentMode.cash) {
      return ref.read(cartNotifierProvider).totals.total;
    } else if (_paymentMode == SalePaymentMode.credit) {
      return const Money.zero();
    } else {
      try {
        return Money.fromInput(_paidAmountController.text);
      } catch (_) {
        return const Money.zero();
      }
    }
  }

  Money _computeRequestedCredit(Money total) {
    if (_paymentMode == SalePaymentMode.cash) {
      return const Money.zero();
    } else if (_paymentMode == SalePaymentMode.credit) {
      return total;
    } else {
      final paid = _paidAmount;
      return paid < total ? total - paid : const Money.zero();
    }
  }

  void _showUnknownBarcodeDialog(String barcode) {
    QuickAddProductSheet.show(context, barcode: barcode);
    ref.read(cartNotifierProvider.notifier).clearUnknownBarcode();
  }

  Future<void> _handleSaveInvoice() async {
    setState(() => _errorMessage = null);

    final cartState = ref.read(cartNotifierProvider);
    if (cartState.cart.isEmpty) {
      setState(() => _errorMessage = 'الفاتورة فارغة، يرجى إضافة أصناف أولاً');
      return;
    }

    final total = cartState.totals.total;

    // Credit & partial payment validation
    if (_paymentMode != SalePaymentMode.cash && _selectedCustomer == null) {
      setState(() => _errorMessage = 'يجب اختيار عميل للبيع الآجل أو الجزئي');
      return;
    }

    if (_paymentMode == SalePaymentMode.split) {
      final paid = _paidAmount;
      if (paid.piasters <= 0 || paid >= total) {
        setState(() => _errorMessage = 'في الدفع الجزئي يجب أن يكون المدفوع أكبر من صفر وأقل من الإجمالي');
        return;
      }
    }

    await _executeSaleTransaction();
  }

  Future<void> _executeSaleTransaction({
    bool creditOverrideApproved = false,
    int? approverId,
  }) async {
    final activeShift = ref.read(openShiftStreamProvider).value;
    if (activeShift == null) {
      setState(() => _errorMessage = 'لا توجد وردية مفتوحة لتسجيل الفاتورة');
      return;
    }

    final currentUser = ref.read(currentUserProvider);
    if (currentUser == null) return;

    final cartState = ref.read(cartNotifierProvider);
    setState(() => _isProcessing = true);

    try {
      final invoiceService = ref.read(invoiceServiceProvider);
      final paidPiasters = _paidAmount.piasters;
      final previousBalancePiasters = _selectedCustomer?.balance.piasters;

      final invoiceDetails = await invoiceService.createSale(
        CreateSaleParams(
          cart: cartState.cart,
          userId: currentUser.id,
          shiftId: activeShift.id,
          paidAmountPiasters: paidPiasters,
          customerId: _selectedCustomer?.customer.id,
          note: _notesController.text.trim().isNotEmpty ? _notesController.text.trim() : null,
          creditOverrideApproved: creditOverrideApproved,
          approverId: approverId,
        ),
      );

      // Sale succeeded! Clear local state & cart
      ref.read(cartNotifierProvider.notifier).clearCart();
      _notesController.clear();
      _paidAmountController.clear();

      if (mounted) {
        await WholesaleInvoiceSuccessDialog.show(
          context,
          invoiceDetails: invoiceDetails,
          previousBalancePiasters: previousBalancePiasters,
          tenderedPiasters: paidPiasters,
          onNewInvoice: () {
            setState(() {
              _selectedCustomer = null;
              _paymentMode = SalePaymentMode.cash;
            });
          },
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
        await _handleCreditLimitOverride(e);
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

  Future<void> _handleCreditLimitOverride(CreditLimitExceededException exc) async {
    final policy = ref.read(settingsRepositoryProvider).getString(
          SettingsKeys.creditLimitPolicy,
          defaultValue: 'warn',
        );
    final limit = exc.creditLimit;
    final newBalance = exc.currentBalance + exc.requestedCredit;
    final currentUser = ref.read(currentUserProvider);

    bool creditOverrideApproved = false;
    int? approverId;

    if (policy == 'warn') {
      final confirmed = await ConfirmDialog.show(
        context,
        title: 'تجاوز الحد الائتماني',
        message:
            'العميل سيتجاوز الحد الائتماني (${limit.format()}).\nالرصيد بعد الفاتورة: ${newBalance.format()}.\n\nهل تريد المتابعة؟',
        confirmLabel: 'متابعة البيع',
      );
      if (confirmed != true) return;
      creditOverrideApproved = true;
    } else if (policy == 'block') {
      final isSupervisor = currentUser != null &&
          (currentUser.role == UserRole.owner.value ||
              currentUser.role == UserRole.manager.value);

      if (isSupervisor) {
        final confirmed = await ConfirmDialog.show(
          context,
          title: 'تجاوز الحد الائتماني (صلاحية مدير)',
          message:
              'العميل سيتجاوز الحد الائتماني المسموح به (${limit.format()}).\nالرصيد بعد الفاتورة: ${newBalance.format()}.\n\nبصفتك مديراً، هل توافق على تجاوز الحد وإتمام الفاتورة؟',
          confirmLabel: 'موافقة وإتمام',
        );
        if (confirmed != true) return;
        creditOverrideApproved = true;
        approverId = currentUser.id;
      } else {
        final supervisor = await SupervisorPinDialog.show(
          context,
          title: 'مطلوب إذن المدير لتجاوز الحد',
          message:
              'العميل سيتجاوز الحد الائتماني (${limit.format()}). يرجى إدخال الرقم السري للمدير للموافقة على الفاتورة.',
        );
        if (supervisor == null) return;
        creditOverrideApproved = true;
        approverId = supervisor.id;
      }
    }

    if (creditOverrideApproved) {
      await _executeSaleTransaction(
        creditOverrideApproved: true,
        approverId: approverId,
      );
    }
  }

  Future<void> _openProductSearch() async {
    await showAppSheet<void>(
      context: context,
      builder: (_) => ProductSearchSheet(
        onProductSelected: (product, {package}) {
          ref.read(cartNotifierProvider.notifier).addProduct(product, package: package);
        },
      ),
    );
  }

  Future<void> _openCameraScanner() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BrandRadii.card)),
        child: SizedBox(
          width: 360,
          height: 380,
          child: Column(
            children: [
              AppBar(
                title: const Text('مسح الباركود'),
                leading: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ),
              Expanded(
                child: BarcodeScannerWidget(
                  onBarcodeScanned: (code) {
                    Navigator.of(ctx).pop();
                    ref.read(cartNotifierProvider.notifier).scanBarcode(code);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openPackageSwitcher(CartLine line) async {
    final productRepo = ref.read(productRepositoryProvider);
    final product = await productRepo.getProductById(line.productId);
    if (product != null && mounted) {
      await WholesaleUnitPackagePickerSheet.show(
        context,
        line: line,
        product: product,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cartState = ref.watch(cartNotifierProvider);
    final cartNotifier = ref.read(cartNotifierProvider.notifier);
    final total = cartState.totals.total;
    final requestedCredit = _computeRequestedCredit(total);

    // Listen for unknown barcodes
    ref.listen(cartNotifierProvider.select((s) => s.unknownBarcode), (prev, next) {
      if (next != null && next.isNotEmpty) {
        _showUnknownBarcodeDialog(next);
      }
    });

    return HardwareScannerListener(
      onBarcodeScanned: (code) => cartNotifier.scanBarcode(code),
      child: Scaffold(
        backgroundColor: BrandColors.paper,
        appBar: AppBar(
          title: const Text('فاتورة مبيعات جملة'),
          actions: [
            // Price tier indicator / toggle
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: BrandColors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: () => cartNotifier.togglePriceTier(),
              icon: const Icon(Icons.swap_horiz, size: 18),
              label: Text(
                cartState.priceTier == 'wholesale' ? 'سعر الجملة' : 'سعر القطاعي',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),
            // Clear cart button
            if (cartState.cart.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.delete_sweep_outlined),
                tooltip: 'مسح الفاتورة',
                onPressed: () async {
                  final confirmed = await ConfirmDialog.show(
                    context,
                    title: 'مسح الفاتورة',
                    message: 'هل تريد مسح جميع الأصناف من الفاتورة؟',
                    confirmLabel: 'مسح الكل',
                    isDestructive: true,
                  );
                  if (confirmed == true) {
                    cartNotifier.clearCart();
                  }
                },
              ),
          ],
        ),
        body: Column(
          children: [
            // Top Customer & Search Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              color: BrandColors.surface,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Customer row
                  CheckoutCustomerPicker(
                    selectedCustomer: _selectedCustomer,
                    requestedCredit: requestedCredit,
                    onCustomerChanged: (cust) {
                      setState(() {
                        _selectedCustomer = cust;
                        if (cust == null && _paymentMode != SalePaymentMode.cash) {
                          _paymentMode = SalePaymentMode.cash;
                        }
                      });
                      cartNotifier.setCustomer(cust?.customer.id);
                    },
                  ),
                  const SizedBox(height: 10),

                  // Product search & Scan row
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(BrandRadii.input),
                            ),
                          ),
                          icon: const Icon(Icons.search, color: BrandColors.primary),
                          label: const Text(
                            'ابحث بالاسم أو الباركود لإضافة صنف...',
                            style: TextStyle(
                              fontSize: 13,
                              color: BrandColors.onSurfaceVariant,
                            ),
                          ),
                          onPressed: _openProductSearch,
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        icon: const Icon(Icons.qr_code_scanner),
                        tooltip: 'مسح الباركود بالكاميرا',
                        onPressed: _openCameraScanner,
                      ),
                    ],
                  ),
                ],
              ),
            ),

            if (_errorMessage != null)
              Container(
                margin: const EdgeInsets.all(12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: BrandColors.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(BrandRadii.input),
                  border: Border.all(color: BrandColors.error.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: BrandColors.error, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(color: BrandColors.error, fontSize: 13),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 16),
                      onPressed: () => setState(() => _errorMessage = null),
                    ),
                  ],
                ),
              ),

            // Invoice Lines Table / List
            Expanded(
              child: cartState.cart.isEmpty
                  ? EmptyState(
                      icon: Icons.receipt_long_outlined,
                      title: 'الفاتورة فارغة',
                      description: 'ابحث عن صنف بالاسم أو امسح الباركود للبدء في تجهيز الفاتورة',
                      actionLabel: 'إضافة صنف',
                      onActionPressed: _openProductSearch,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      itemCount: cartState.cart.lines.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final line = cartState.cart.lines[index];
                        return _buildInvoiceLineCard(context, index, line);
                      },
                    ),
            ),

            // Bottom Sticky Totals, Payment & Save Panel
            _buildBottomCheckoutPanel(context, cartState),
          ],
        ),
      ),
    );
  }

  Widget _buildInvoiceLineCard(BuildContext context, int index, CartLine line) {
    final cartNotifier = ref.read(cartNotifierProvider.notifier);
    final hasDiscount = line.lineDiscount.piasters > 0;
    final isPackage = line.packageId != null;

    return Card(
      elevation: 0,
      color: BrandColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.card),
        side: const BorderSide(color: BrandColors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top: Item Name, Barcode & Delete action
            Row(
              children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor: BrandColors.primary.withValues(alpha: 0.1),
                  child: Text(
                    '${index + 1}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: BrandColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        line.productName,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: BrandColors.ink,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (line.barcode != null && line.barcode!.isNotEmpty)
                        Text(
                          line.barcode!,
                          style: const TextStyle(
                            fontSize: 11,
                            color: BrandColors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 20, color: BrandColors.error),
                  tooltip: 'حذف الصنف',
                  onPressed: () {
                    cartNotifier.removeLine(line.id);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('تم حذف ${line.productName}'),
                        duration: const Duration(seconds: 3),
                        action: SnackBarAction(
                          label: 'تراجع',
                          onPressed: () => cartNotifier.undoRemoveLine(),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
            const Divider(height: 14),

            // Middle: Unit/Package selector, Stepper, Price & Total
            Row(
              children: [
                // Unit / Package Chip (tap to switch)
                InkWell(
                  onTap: () => _openPackageSwitcher(line),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: isPackage
                          ? BrandColors.primary.withValues(alpha: 0.12)
                          : BrandColors.outlineVariant.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isPackage ? BrandColors.primary : BrandColors.outlineVariant,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isPackage ? Icons.inventory_2 : Icons.straighten,
                          size: 14,
                          color: isPackage ? BrandColors.primary : BrandColors.ink,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          line.unitName,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isPackage ? BrandColors.primary : BrandColors.ink,
                          ),
                        ),
                        const Icon(Icons.arrow_drop_down, size: 16),
                      ],
                    ),
                  ),
                ),
                const Spacer(),

                // Quantity stepper
                Container(
                  decoration: BoxDecoration(
                    color: BrandColors.paper,
                    borderRadius: BorderRadius.circular(BrandRadii.input),
                    border: Border.all(color: BrandColors.outlineVariant),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove, size: 16),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                        onPressed: () => cartNotifier.adjustQuantity(line.id, const Qty(-1000)),
                      ),
                      InkWell(
                        onTap: () => EditLinePriceDialog.show(context, line: line),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text(
                            line.qty.format(),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add, size: 16),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                        onPressed: () => cartNotifier.adjustQuantity(line.id, const Qty(1000)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Bottom: Unit Price, Discount & Line Total
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    key: ValueKey('edit_price_${line.id}'),
                    onTap: () => EditLinePriceDialog.show(context, line: line),
                    borderRadius: BorderRadius.circular(4),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'سعر الوحدة: ',
                            style: TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                          ),
                          Flexible(
                            child: MoneyText.fromMoney(
                              line.unitPrice,
                              fontSize: 12,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.edit_outlined, size: 12, color: BrandColors.primary),
                        ],
                      ),
                    ),
                  ),
                ),
                if (hasDiscount) ...[
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: BrandColors.error.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'خصم: -${line.lineDiscount.formatPounds()} ج.م',
                      style: const TextStyle(fontSize: 11, color: BrandColors.error, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('الإجمالي: ', style: TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant)),
                    MoneyText.fromMoney(
                      line.lineTotal,
                      fontSize: 13,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: BrandColors.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (line.note != null && line.note!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'ملاحظة: ${line.note!}',
                style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: BrandColors.onSurfaceVariant),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBottomCheckoutPanel(BuildContext context, CartState cartState) {
    final totals = cartState.totals;
    final total = totals.total;
    final subtotal = totals.subtotal;
    final discount = totals.discountAmount;

    final customer = _selectedCustomer;
    final previousBalance = customer?.balance ?? const Money.zero();
    final requestedCredit = _computeRequestedCredit(total);
    final projectedNewBalance = previousBalance + requestedCredit;

    return Container(
      decoration: BoxDecoration(
        color: BrandColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(BrandRadii.bottomSheet)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            offset: const Offset(0, -2),
            blurRadius: 8,
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Subtotal & Invoice Discount
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Text(
                      'إجمالي الأصناف: ',
                      style: TextStyle(fontSize: 13, color: BrandColors.onSurfaceVariant),
                    ),
                    MoneyText.fromMoney(subtotal, fontSize: 13),
                  ],
                ),
                InkWell(
                  onTap: () {
                    showAppSheet<void>(
                      context: context,
                      builder: (_) => CartDiscountSheet(
                        totals: totals,
                        currentDiscount: cartState.cart.discount,
                        onDiscountApplied: (d) {
                          ref.read(cartNotifierProvider.notifier).setDiscount(d);
                          Navigator.of(context).pop();
                        },
                        onDiscountRemoved: () {
                          ref.read(cartNotifierProvider.notifier).setDiscount(null);
                          Navigator.of(context).pop();
                        },
                      ),
                    );
                  },
                  child: Row(
                    children: [
                      Text(
                        discount.piasters > 0
                            ? 'خصم الفاتورة: -${discount.formatPounds()} ج.م'
                            : 'إضافة خصم عام',
                        style: TextStyle(
                          fontSize: 12,
                          color: discount.piasters > 0 ? BrandColors.error : BrandColors.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.edit_outlined,
                        size: 14,
                        color: discount.piasters > 0 ? BrandColors.error : BrandColors.primary,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 16),

            // Payment Mode selector & Paid input
            Row(
              children: [
                const Text(
                  'طريقة الدفع:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SegmentedButton<SalePaymentMode>(
                    segments: const [
                      ButtonSegment(value: SalePaymentMode.cash, label: Text('نقدي')),
                      ButtonSegment(value: SalePaymentMode.credit, label: Text('آجل')),
                      ButtonSegment(value: SalePaymentMode.split, label: Text('جزئي')),
                    ],
                    selected: {_paymentMode},
                    onSelectionChanged: (selected) {
                      setState(() {
                        _paymentMode = selected.first;
                        if (_paymentMode == SalePaymentMode.split && _paidAmountController.text.isEmpty) {
                          _paidAmountController.text = (total.pounds / 2).toStringAsFixed(0);
                        }
                      });
                    },
                  ),
                ),
              ],
            ),

            if (_paymentMode == SalePaymentMode.split) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  const Text('المدفوع نقدًا (ج.م):', style: TextStyle(fontSize: 12)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _paidAmountController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.input)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'المتبقي آجل: ${requestedCredit.formatPounds()} ج.م',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: BrandColors.warning),
                  ),
                ],
              ),
            ],

            // Customer balance preview (if customer selected)
            if (customer != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: BrandColors.paper,
                  borderRadius: BorderRadius.circular(BrandRadii.input),
                  border: Border.all(color: BrandColors.outlineVariant),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'الرصيد السابق: ${previousBalance.formatPounds()} ج.م',
                      style: const TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant),
                    ),
                    Text(
                      'الرصيد بعد الفاتورة: ${projectedNewBalance.formatPounds()} ج.م',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: projectedNewBalance.piasters > 0 ? BrandColors.error : BrandColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),

            // Optional invoice note field
            TextField(
              controller: _notesController,
              decoration: InputDecoration(
                isDense: true,
                hintText: 'ملاحظات الفاتورة والتسليم (اختياري)...',
                hintStyle: const TextStyle(fontSize: 12),
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.input)),
                prefixIcon: const Icon(Icons.notes, size: 16),
              ),
            ),
            const SizedBox(height: 12),

            // Net Total & Save Button
            Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'الصافي المطلوب',
                      style: TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant),
                    ),
                    MoneyText.fromMoney(
                      total,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: BrandColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: AppButton(
                    text: _isProcessing ? 'جاري الحفظ...' : 'حفظ الفاتورة وعرض A4',
                    icon: Icons.check,
                    isLoading: _isProcessing,
                    onPressed: (cartState.cart.isEmpty || _isProcessing)
                        ? null
                        : _handleSaveInvoice,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
