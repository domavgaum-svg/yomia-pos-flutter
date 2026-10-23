import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/money/money.dart';
import '../../../../core/widgets/app_button.dart';
import '../../data/shift_providers.dart';
import '../../domain/models/shift_models.dart';
import 'z_report_sheet.dart';

/// Modal bottom sheet for closing a shift with live difference calculation and audit.
class CloseShiftSheet extends ConsumerStatefulWidget {
  const CloseShiftSheet({
    required this.shift,
    super.key,
  });

  final Shift shift;

  static Future<void> show(BuildContext context, Shift shift) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: CloseShiftSheet(shift: shift),
      ),
    );
  }

  @override
  ConsumerState<CloseShiftSheet> createState() => _CloseShiftSheetState();
}

class _CloseShiftSheetState extends ConsumerState<CloseShiftSheet> {
  final _formKey = GlobalKey<FormState>();
  final _countedCashController = TextEditingController();
  final _noteController = TextEditingController();

  bool _isClosing = false;
  String? _error;
  ShiftCashSummary? _summary;
  bool _isLoadingSummary = true;

  @override
  void initState() {
    super.initState();
    _loadSummary();
  }

  @override
  void dispose() {
    _countedCashController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _loadSummary() async {
    try {
      final shiftService = ref.read(shiftServiceProvider);
      final res = await shiftService.computeExpectedCash(widget.shift.id);
      if (mounted) {
        setState(() {
          _summary = res;
          _isLoadingSummary = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'تعذر حساب النقدية المتوقعة: $e';
          _isLoadingSummary = false;
        });
      }
    }
  }

  int? get _currentCountedPiasters {
    final text = _countedCashController.text.trim();
    if (text.isEmpty) return null;
    return Money.tryFromInput(text)?.piasters;
  }

  int? get _currentDifference {
    if (_summary == null || _currentCountedPiasters == null) return null;
    return _currentCountedPiasters! - _summary!.expectedCash;
  }

  bool get _requiresNote {
    final diff = _currentDifference;
    if (diff == null) return false;
    return diff.abs() >= 5000; // 50 EGP threshold
  }

  Future<void> _closeShift() async {
    if (!_formKey.currentState!.validate()) return;

    final currentUser = ref.read(currentUserProvider);
    if (currentUser == null) {
      setState(() => _error = 'يجب تسجيل الدخول أولاً');
      return;
    }

    final countedPiasters = _currentCountedPiasters;
    if (countedPiasters == null || countedPiasters < 0) {
      setState(() => _error = 'يرجى إدخال المبلغ المحصي بشكل صحيح');
      return;
    }

    setState(() {
      _isClosing = true;
      _error = null;
    });

    try {
      final shiftService = ref.read(shiftServiceProvider);
      final closed = await shiftService.closeShift(
        shiftId: widget.shift.id,
        userId: currentUser.id,
        userRole: UserRole.fromValue(currentUser.role),
        countedCash: countedPiasters,
        note: _noteController.text.trim(),
      );

      // Invalidate stream providers
      ref.invalidate(openShiftStreamProvider);
      ref.invalidate(closedShiftsStreamProvider);
      ref.invalidate(activeShiftSummaryProvider);

      if (mounted) {
        Navigator.of(context).pop();
        // Show Z Report immediately
        await ZReportSheet.show(context, closed);
      }
    } on AppException catch (e) {
      setState(() {
        _error = e.message;
        _isClosing = false;
      });
    } catch (e) {
      setState(() {
        _error = 'حدث خطأ أثناء الإغلاق: $e';
        _isClosing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final diff = _currentDifference;

    return Container(
      decoration: const BoxDecoration(
        color: BrandColors.card,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: _isLoadingSummary
          ? const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))
          : Form(
              key: _formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'إغلاق الوردية وحساب الدرج',
                          style: TextStyle(
                            fontSize: 18,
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
                    const SizedBox(height: 12),

                    // Expected Cash Breakdown Card
                    if (_summary != null) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: BrandColors.paper,
                          borderRadius: BorderRadius.circular(BrandRadii.card),
                          border: Border.all(color: BrandColors.outlineVariant),
                        ),
                        child: Column(
                          children: [
                            _buildLine('بداية الوردية:', Money(_summary!.openingCash).format()),
                            _buildLine('مبيعات نقدية (+):', Money(_summary!.cashSalesTotal).format()),
                            if (_summary!.cashReturnsTotal > 0)
                              _buildLine('مرتجعات نقدية (-):', Money(_summary!.cashReturnsTotal).format(), isRed: true),
                            if (_summary!.cashPaymentsTotal > 0)
                              _buildLine('تحصيل ديون (+):', Money(_summary!.cashPaymentsTotal).format()),
                            if (_summary!.depositsTotal > 0)
                              _buildLine('إيداعات نقدية (+):', Money(_summary!.depositsTotal).format()),
                            if (_summary!.outgoingTotal > 0)
                              _buildLine('مصروفات ومسحوبات (-):', Money(_summary!.outgoingTotal).format(), isRed: true),
                            const Divider(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'النقدية المتوقعة في الدرج:',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                ),
                                Text(
                                  Money(_summary!.expectedCash).format(),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: BrandColors.brandGreen,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),

                    // Counted cash input
                    TextFormField(
                      controller: _countedCashController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      autofocus: true,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: 'الفلوس اللي في الدرج فعلاً (ج.م) *',
                        hintText: '0.00',
                        suffixText: 'ج.م',
                        prefixIcon: const Icon(Icons.point_of_sale, color: BrandColors.brandGreen),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.card)),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'يرجى إدخال المبلغ المحصي في الدرج';
                        }
                        try {
                          final m = Money.fromInput(val.trim());
                          if (m.piasters < 0) return 'المبلغ لا يمكن أن يكون سالباً';
                        } catch (_) {
                          return 'صيغة المبلغ غير صحيحة';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),

                    // Live Difference Indicator
                    if (diff != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: diff == 0
                              ? BrandColors.success.withValues(alpha: 0.1)
                              : diff < 0
                                  ? BrandColors.error.withValues(alpha: 0.1)
                                  : BrandColors.brandAmber.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(BrandRadii.card),
                          border: Border.all(
                            color: diff == 0
                                ? BrandColors.success
                                : diff < 0
                                    ? BrandColors.error
                                    : BrandColors.brandAmber,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                diff == 0
                                    ? 'الدرج متطابق تماماً'
                                    : diff < 0
                                        ? 'عجز في النقدية:'
                                        : 'زيادة في النقدية:',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: diff == 0
                                      ? BrandColors.success
                                      : diff < 0
                                          ? BrandColors.error
                                          : BrandColors.warning,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              Money(diff.abs()).format(),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: diff == 0
                                    ? BrandColors.success
                                    : diff < 0
                                        ? BrandColors.error
                                        : BrandColors.warning,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Note field (mandatory if >= 50 EGP discrepancy)
                    TextFormField(
                      controller: _noteController,
                      decoration: InputDecoration(
                        labelText: _requiresNote ? 'سبب العجز / الزيادة (مطلوب) *' : 'ملاحظات الإغلاق (اختياري)',
                        hintText: _requiresNote
                            ? 'اكتب توضيحاً لسبب الفارق في الدرج...'
                            : 'أي ملاحظات إضافية...',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.card)),
                      ),
                      validator: (val) {
                        if (_requiresNote && (val == null || val.trim().isEmpty)) {
                          return 'يجب كتابة سبب العجز أو الزيادة عند تجاوز حد 50 ج.م';
                        }
                        return null;
                      },
                    ),

                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        style: const TextStyle(color: BrandColors.error, fontWeight: FontWeight.bold),
                      ),
                    ],

                    const SizedBox(height: 24),
                    AppButton(
                      text: _isClosing ? 'جاري الإغلاق...' : 'تأكيد إغلاق الوردية والترحيل',
                      onPressed: _isClosing ? null : _closeShift,
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildLine(String label, String value, {bool isRed = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 13, color: BrandColors.onSurfaceVariant)),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isRed ? BrandColors.error : BrandColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
