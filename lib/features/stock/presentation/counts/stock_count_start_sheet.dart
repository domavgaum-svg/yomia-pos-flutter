import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../shifts/data/shift_providers.dart';
import '../../data/stock_count_providers.dart';
import '../../domain/models/stock_count_models.dart';

class StockCountStartSheet extends ConsumerStatefulWidget {
  const StockCountStartSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: BrandColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(BrandRadii.card)),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: const StockCountStartSheet(),
      ),
    );
  }

  @override
  ConsumerState<StockCountStartSheet> createState() => _StockCountStartSheetState();
}

class _StockCountStartSheetState extends ConsumerState<StockCountStartSheet> {
  StockCountScope _scope = StockCountScope.full;
  final _noteController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _handleStart() async {
    final currentUser = ref.read(currentUserProvider);
    if (currentUser == null) return;

    setState(() => _isLoading = true);
    try {
      final service = ref.read(stockCountServiceProvider);
      final count = await service.startCount(
        userId: currentUser.id,
        userRole: UserRole.fromValue(currentUser.role),
        scope: _scope,
        note: _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
      );

      if (mounted) {
        Navigator.of(context).pop();
        await context.push('/stock/counts/${count.id}');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('خطأ أثناء بدء الجرد: $e'),
            backgroundColor: BrandColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final openShiftAsync = ref.watch(openShiftStreamProvider);
    final hasOpenShift = openShiftAsync.value != null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.inventory_2_outlined, color: BrandColors.brandGreen, size: 28),
              const SizedBox(width: 12),
              const Text(
                'بدء عملية جرد المخزن',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: BrandColors.onSurface,
                ),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Open shift warning per docs/03 §11
          if (hasOpenShift) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: BrandColors.warningContainer,
                borderRadius: BorderRadius.circular(BrandRadii.card),
                border: Border.all(color: BrandColors.warning.withValues(alpha: 0.4)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, color: BrandColors.warning, size: 24),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'تنبيه: يوجد وردية مفتوحة حالياً. الأفضل إغلاق الوردية أولاً لضمان عدم حدوث حركات بيع أثناء الجرد تؤثر على الحساب.',
                      style: TextStyle(fontSize: 12, color: BrandColors.onSurface),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          const Text(
            'اختر نطاق الجرد:',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 8),

          RadioGroup<StockCountScope>(
            groupValue: _scope,
            onChanged: (val) {
              if (val != null) setState(() => _scope = val);
            },
            child: const Column(
              children: [
                RadioListTile<StockCountScope>(
                  value: StockCountScope.full,
                  title: Text('جرد كلي شامل'),
                  subtitle: Text('يشمل جميع المنتجات المتابعة في المخزن. الأصناف غير المجرودة يتم مراجعتها في النهاية.'),
                  activeColor: BrandColors.brandGreen,
                ),
                RadioListTile<StockCountScope>(
                  value: StockCountScope.partial,
                  title: Text('جرد جزئي'),
                  subtitle: Text('جرد مخصص لأصناف معينة يتم مسحها فقط، دون التأثير على باقي منتجات المخزن.'),
                  activeColor: BrandColors.brandGreen,
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),
          TextField(
            controller: _noteController,
            decoration: const InputDecoration(
              labelText: 'ملاحظات الجرد (اختياري)',
              hintText: 'مثال: جرد نهاية الأسبوع / جرد قسم الألبان',
              border: OutlineInputBorder(),
            ),
            maxLines: 2,
          ),
          const SizedBox(height: 24),

          AppButton(
            text: 'بدء الجرد الآن',
            icon: Icons.play_arrow,
            isLoading: _isLoading,
            onPressed: _handleStart,
          ),
        ],
      ),
    );
  }
}
