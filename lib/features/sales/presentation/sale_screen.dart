import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/brand_tokens.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/quantity/qty.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../../catalog/presentation/widgets/barcode_scanner_widget.dart';
import '../../catalog/presentation/widgets/hardware_scanner_listener.dart';
import '../data/cart_notifier.dart';
import '../data/cart_state.dart';
import '../data/sales_providers.dart';
import 'widgets/cart_discount_sheet.dart';
import 'widgets/cart_item_tile.dart';
import 'widgets/cart_totals_bar.dart';
import 'widgets/held_carts_sheet.dart';
import 'widgets/park_cart_dialog.dart';
import 'widgets/payment_sheet.dart';
import 'widgets/product_search_sheet.dart';
import 'widgets/quick_add_product_sheet.dart';

class SaleScreen extends ConsumerStatefulWidget {
  const SaleScreen({super.key});

  @override
  ConsumerState<SaleScreen> createState() => _SaleScreenState();
}

class _SaleScreenState extends ConsumerState<SaleScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      ref.read(saleCameraExpandedProvider.notifier).setExpanded(false);
    }
  }

  @override
  void deactivate() {
    ref.read(saleCameraExpandedProvider.notifier).setExpanded(false);
    super.deactivate();
  }
  @override
  Widget build(BuildContext context) {
    final cartState = ref.watch(cartNotifierProvider);
    final cartNotifier = ref.read(cartNotifierProvider.notifier);
    final heldCartsAsync = ref.watch(heldCartsStreamProvider);
    final heldCount = heldCartsAsync.value?.length ?? 0;

    // Listen for unknown barcode events
    ref.listen(cartNotifierProvider.select((s) => s.unknownBarcode), (prev, next) {
      if (next != null && next.isNotEmpty) {
        _showUnknownBarcodeDialog(next);
      }
    });

    return HardwareScannerListener(
      onBarcodeScanned: (barcode) {
        cartNotifier.scanBarcode(barcode);
      },
      child: Scaffold(
        backgroundColor: BrandColors.paper,
        appBar: AppBar(
          title: const Text('نقطة البيع'),
          actions: [
            // Price tier toggle (if applicable)
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: BrandColors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: () => cartNotifier.togglePriceTier(),
              icon: const Icon(Icons.swap_horiz, size: 18),
              label: Text(
                cartState.priceTier == 'wholesale' ? 'جملة' : 'قطاعي',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),

            // Held carts icon with badge
            Stack(
              alignment: Alignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.pause_circle_outline),
                  tooltip: 'الفواتير المعلقة',
                  onPressed: () => _openHeldCartsSheet(context),
                ),
                if (heldCount > 0)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: BrandColors.brandAmber,
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                      alignment: Alignment.center,
                      child: Text(
                        '$heldCount',
                        style: const TextStyle(
                          color: BrandColors.ink,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),

            // Quick lock action
            IconButton(
              icon: const Icon(Icons.lock_outline),
              tooltip: 'قفل سريع',
              onPressed: () {
                ref.read(authServiceProvider).lock();
              },
            ),

            // Popup menu: park or clear cart
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              onSelected: (val) async {
                if (val == 'park') {
                  final name = await ParkCartDialog.show(context);
                  if (name != null) {
                    final currentUser = ref.read(currentUserProvider);
                    await cartNotifier.parkCart(
                      name: name.isEmpty ? null : name,
                      userId: currentUser?.id ?? 1,
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم تعليق الفاتورة بنجاح')),
                      );
                    }
                  }
                } else if (val == 'clear') {
                  final confirm = await ConfirmDialog.show(
                    context,
                    title: 'تفريغ الفاتورة',
                    message: 'هل أنت متأكد من مسح جميع الأصناف من الفاتورة الحالية؟',
                    confirmLabel: 'تفريغ',
                    isDestructive: true,
                  );
                  if (confirm == true) {
                    cartNotifier.clearCart();
                  }
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'park',
                  enabled: cartState.isNotEmpty,
                  child: const Row(
                    children: [
                      Icon(Icons.pause, size: 20, color: BrandColors.ink),
                      SizedBox(width: 8),
                      Text('تعليق الفاتورة'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'clear',
                  enabled: cartState.isNotEmpty,
                  child: const Row(
                    children: [
                      Icon(Icons.delete_sweep_outlined, size: 20, color: BrandColors.error),
                      SizedBox(width: 8),
                      Text('تفريغ السلة', style: TextStyle(color: BrandColors.error)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        body: Column(
          children: [
            // Collapsible scanner strip & actions
            _buildScannerStrip(context, cartNotifier),

            // Cart line items list
            Expanded(
              child: cartState.isEmpty
                  ? EmptyState(
                      icon: Icons.shopping_basket_outlined,
                      title: 'السلة فارغة',
                      description: 'امسح باركود المنتج أو اضغط للبحث والإضافة',
                      actionLabel: 'بحث عن منتج',
                      onActionPressed: () => _openProductSearchSheet(context),
                    )
                  : ListView.builder(
                      itemCount: cartState.cart.lines.length,
                      itemBuilder: (context, index) {
                        final line = cartState.cart.lines[index];
                        return CartItemTile(
                          line: line,
                          onIncrement: () => cartNotifier.adjustQuantity(
                            line.id,
                            const Qty(1000),
                          ),
                          onDecrement: () => cartNotifier.adjustQuantity(
                            line.id,
                            const Qty(-1000),
                          ),
                          onQuantitySet: (qty) =>
                              cartNotifier.setLineQuantity(line.id, qty),
                          onDelete: () {
                            cartNotifier.removeLine(line.id);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('تم حذف ${line.productName}'),
                                action: SnackBarAction(
                                  label: 'تراجع',
                                  onPressed: () => cartNotifier.undoRemoveLine(),
                                ),
                                duration: const Duration(seconds: 4),
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),

            // Bottom totals and payment CTA bar
            CartTotalsBar(
              totals: cartState.totals,
              onDiscountTap: () => _openDiscountSheet(context, cartState, cartNotifier),
              onPayTap: () {
                ref.read(saleCameraExpandedProvider.notifier).setExpanded(false);
                PaymentSheet.show(context);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScannerStrip(BuildContext context, CartNotifier cartNotifier) {
    final isCameraExpanded = ref.watch(saleCameraExpandedProvider);

    return Container(
      decoration: BoxDecoration(
        color: BrandColors.surface,
        border: Border(
          bottom: BorderSide(color: BrandColors.outlineVariant.withValues(alpha: 0.6)),
        ),
      ),
      child: Column(
        children: [
          if (isCameraExpanded)
            SizedBox(
              height: 200,
              child: BarcodeScannerWidget(
                onBarcodeScanned: (barcode) {
                  cartNotifier.scanBarcode(barcode);
                },
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      side: const BorderSide(color: BrandColors.outlineVariant),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(BrandRadii.button),
                      ),
                    ),
                    icon: const Icon(Icons.search, size: 20, color: BrandColors.primary),
                    label: const Text(
                      'بحث بالاسم أو الكود',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: BrandColors.ink,
                      ),
                    ),
                    onPressed: () => _openProductSearchSheet(context),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  icon: Icon(
                    isCameraExpanded ? Icons.camera_alt : Icons.camera_alt_outlined,
                  ),
                  tooltip: isCameraExpanded ? 'إغلاق الكاميرا' : 'فتح الكاميرا للمسح',
                  onPressed: () {
                    ref.read(saleCameraExpandedProvider.notifier).toggle();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openProductSearchSheet(BuildContext context) {
    ref.read(saleCameraExpandedProvider.notifier).setExpanded(false);
    showAppSheet<void>(
      context: context,
      builder: (_) => ProductSearchSheet(
        onProductSelected: (product, {package}) {
          ref.read(cartNotifierProvider.notifier).addProduct(product, package: package);
        },
      ),
    );
  }

  void _openHeldCartsSheet(BuildContext context) {
    ref.read(saleCameraExpandedProvider.notifier).setExpanded(false);
    showAppSheet<void>(
      context: context,
      builder: (_) => HeldCartsSheet(
        onResumeCart: (uuid) async {
          final success =
              await ref.read(cartNotifierProvider.notifier).resumeCart(uuid);
          if (success && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('تم استعادة الفاتورة المعلقة بنجاح')),
            );
          }
        },
      ),
    );
  }

  void _openDiscountSheet(
    BuildContext context,
    CartState cartState,
    CartNotifier cartNotifier,
  ) {
    ref.read(saleCameraExpandedProvider.notifier).setExpanded(false);
    showAppSheet<void>(
      context: context,
      builder: (_) => CartDiscountSheet(
        totals: cartState.totals,
        currentDiscount: cartState.cart.discount,
        onDiscountApplied: (discount) {
          cartNotifier.setDiscount(discount);
        },
        onDiscountRemoved: () {
          cartNotifier.setDiscount(null);
        },
      ),
    );
  }

  void _showUnknownBarcodeDialog(String barcode) {
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.help_outline, color: BrandColors.brandAmber),
            SizedBox(width: 8),
            Text('باركود غير مسجل'),
          ],
        ),
        content: Text(
          'الباركود "$barcode" غير مسجل في قائمة المنتجات.\nهل تريد تسجيله وإضافته؟',
        ),
        actions: [
          TextButton(
            onPressed: () {
              ref.read(cartNotifierProvider.notifier).clearUnknownBarcode();
              Navigator.of(dialogCtx).pop();
            },
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: BrandColors.primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              ref.read(cartNotifierProvider.notifier).clearUnknownBarcode();
              Navigator.of(dialogCtx).pop();
              QuickAddProductSheet.show(context, barcode: barcode);
            },
            child: const Text('إضافة منتج جديد'),
          ),
        ],
      ),
    );
  }
}
