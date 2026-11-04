import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/money_text.dart';
import '../../../catalog/domain/models/product_models.dart';
import '../../data/sales_providers.dart';
import '../../domain/models/cart_line.dart';

/// Bottom sheet allowing the user to select or switch the unit/package for a specific
/// invoice line in Wholesale mode (e.g. switching between piece and carton).
class WholesaleUnitPackagePickerSheet extends ConsumerWidget {
  const WholesaleUnitPackagePickerSheet({
    required this.line,
    required this.product,
    super.key,
  });

  final CartLine line;
  final ProductWithDetails product;

  static Future<void> show(
    BuildContext context, {
    required CartLine line,
    required ProductWithDetails product,
  }) {
    return showAppSheet<void>(
      context: context,
      builder: (_) => WholesaleUnitPackagePickerSheet(line: line, product: product),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cartState = ref.watch(cartNotifierProvider);
    final cartNotifier = ref.read(cartNotifierProvider.notifier);
    final calculator = ref.read(cartCalculatorProvider);

    final basePrice = calculator.resolveUnitPrice(
      product: product.product,
      defaultPriceTier: cartState.priceTier,
    );
    final isBaseSelected = line.packageId == null;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.inventory_2_outlined, color: BrandColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  product.product.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: BrandColors.ink,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'اختر الوحدة أو العبوة لهذا الصنف بالفاتورة:',
            style: TextStyle(fontSize: 13, color: BrandColors.onSurfaceVariant),
          ),
          const Divider(height: 20),

          // Base unit option
          InkWell(
            onTap: () {
              cartNotifier.setLinePackage(line.id, product, null);
              Navigator.of(context).pop();
            },
            borderRadius: BorderRadius.circular(BrandRadii.card),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isBaseSelected
                    ? BrandColors.primary.withValues(alpha: 0.1)
                    : BrandColors.surface,
                borderRadius: BorderRadius.circular(BrandRadii.card),
                border: Border.all(
                  color: isBaseSelected ? BrandColors.primary : BrandColors.outlineVariant,
                  width: isBaseSelected ? 1.5 : 1.0,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    isBaseSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                    color: isBaseSelected ? BrandColors.primary : BrandColors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'الوحدة الأساسية (${product.unit.name})',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                        const Text(
                          'معامل التحويل: 1',
                          style: TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  MoneyText.fromMoney(
                    basePrice,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),

          // Packages options
          ...product.activePackages.map((pkg) {
            final isPkgSelected = line.packageId == pkg.id;
            final pkgPrice = calculator.resolveUnitPrice(
              product: product.product,
              package: pkg,
              defaultPriceTier: cartState.priceTier,
            );
            final factor = (pkg.factorMilli / 1000).toStringAsFixed(
              pkg.factorMilli % 1000 == 0 ? 0 : 2,
            );

            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                onTap: () {
                  cartNotifier.setLinePackage(line.id, product, pkg);
                  Navigator.of(context).pop();
                },
                borderRadius: BorderRadius.circular(BrandRadii.card),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isPkgSelected
                        ? BrandColors.primary.withValues(alpha: 0.1)
                        : BrandColors.surface,
                    borderRadius: BorderRadius.circular(BrandRadii.card),
                    border: Border.all(
                      color: isPkgSelected ? BrandColors.primary : BrandColors.outlineVariant,
                      width: isPkgSelected ? 1.5 : 1.0,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isPkgSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                        color: isPkgSelected ? BrandColors.primary : BrandColors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              pkg.name,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                            Text(
                              'عبوة تحتوى على $factor ${product.unit.name}',
                              style: const TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant),
                            ),
                            if (pkg.barcode != null && pkg.barcode!.isNotEmpty)
                              Text(
                                'باركود: ${pkg.barcode!}',
                                style: const TextStyle(fontSize: 10, color: BrandColors.onSurfaceVariant),
                              ),
                          ],
                        ),
                      ),
                      MoneyText.fromMoney(
                        pkgPrice,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
