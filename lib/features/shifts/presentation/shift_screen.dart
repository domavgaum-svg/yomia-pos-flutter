import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/brand_tokens.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/role.dart';
import '../../../core/db/app_database.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../data/shift_providers.dart';
import 'widgets/cash_movement_sheet.dart';
import 'widgets/close_shift_sheet.dart';
import 'widgets/past_shifts_view.dart';

/// Screen S3: Shift management (الوردية وحساب النقدية).
class ShiftScreen extends ConsumerStatefulWidget {
  const ShiftScreen({super.key});

  @override
  ConsumerState<ShiftScreen> createState() => _ShiftScreenState();
}

class _ShiftScreenState extends ConsumerState<ShiftScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  final _openingCashController = TextEditingController();
  final _openNoteController = TextEditingController();
  bool _isOpening = false;
  String? _openError;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _initSuggestedOpening();
  }

  Future<void> _initSuggestedOpening() async {
    final shiftService = ref.read(shiftServiceProvider);
    final suggested = await shiftService.getSuggestedOpeningCash();
    if (suggested > 0 && mounted) {
      _openingCashController.text = Money(suggested).formatPounds();
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _openingCashController.dispose();
    _openNoteController.dispose();
    super.dispose();
  }

  Future<void> _openShift() async {
    final currentUser = ref.read(currentUserProvider);
    if (currentUser == null) {
      setState(() => _openError = 'يجب تسجيل الدخول أولاً');
      return;
    }

    int openingPiasters = 0;
    final text = _openingCashController.text.trim();
    if (text.isNotEmpty) {
      try {
        final m = Money.fromInput(text);
        if (m.piasters < 0) {
          setState(() => _openError = 'المبلغ لا يمكن أن يكون سالباً');
          return;
        }
        openingPiasters = m.piasters;
      } catch (_) {
        setState(() => _openError = 'صيغة المبلغ غير صحيحة');
        return;
      }
    }

    setState(() {
      _isOpening = true;
      _openError = null;
    });

    try {
      final shiftService = ref.read(shiftServiceProvider);
      await shiftService.openShift(
        userId: currentUser.id,
        userRole: UserRole.fromValue(currentUser.role),
        openingCash: openingPiasters,
        note: _openNoteController.text.trim(),
      );

      ref.invalidate(openShiftStreamProvider);
      ref.invalidate(activeShiftSummaryProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم فتح الوردية بنجاح! بالبركة إن شاء الله.'),
            backgroundColor: BrandColors.success,
          ),
        );
      }
    } on AppException catch (e) {
      setState(() {
        _openError = e.message;
        _isOpening = false;
      });
    } catch (e) {
      setState(() {
        _openError = 'حدث خطأ: $e';
        _isOpening = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final openShiftAsync = ref.watch(openShiftStreamProvider);

    return AppScaffold(
      title: 'إدارة الوردية والدرج',
      body: Column(
        children: [
          Container(
            color: BrandColors.card,
            child: TabBar(
              controller: _tabController,
              labelColor: BrandColors.brandGreen,
              unselectedLabelColor: BrandColors.onSurfaceVariant,
              indicatorColor: BrandColors.brandGreen,
              tabs: const [
                Tab(icon: Icon(Icons.point_of_sale), text: 'الوردية الحالية'),
                Tab(icon: Icon(Icons.history), text: 'سجل الورديات السابقة'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                openShiftAsync.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(child: Text('حدث خطأ: $e')),
                  data: (shift) {
                    if (shift == null) {
                      return _buildNoShiftView();
                    }
                    return _buildActiveShiftView(shift);
                  },
                ),
                const PastShiftsView(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoShiftView() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Card(
        elevation: 0,
        color: BrandColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BrandRadii.card),
          side: const BorderSide(color: BrandColors.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: BrandColors.brandAmber.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.lock_clock,
                  color: BrandColors.brandAmber,
                  size: 44,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'لا توجد وردية مفتوحة حالياً',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: BrandColors.ink),
              ),
              const SizedBox(height: 8),
              const Text(
                'لبدء تسجيل المبيعات وحركات النقدية، يرجى فتح وردية وتحديد المبلغ الموجود في الدرج كبداية.',
                textAlign: TextAlign.center,
                style: TextStyle(color: BrandColors.onSurfaceVariant, fontSize: 14),
              ),
              const Divider(height: 32),

              // Opening cash input
              TextField(
                controller: _openingCashController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'مبلغ بداية الوردية (رصيد الدرج)',
                  hintText: '0.00',
                  suffixText: 'ج.م',
                  prefixIcon: const Icon(Icons.attach_money, color: BrandColors.brandGreen),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.card)),
                  helperText: 'يمكن تركها 0 أو إدخال رصيد الفكة الافتتاحي',
                ),
              ),
              const SizedBox(height: 16),

              // Note input
              TextField(
                controller: _openNoteController,
                decoration: InputDecoration(
                  labelText: 'ملاحظة افتتاحية (اختياري)',
                  hintText: 'مثال: بداية وردية الصباح',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.card)),
                ),
              ),

              if (_openError != null) ...[
                const SizedBox(height: 12),
                Text(
                  _openError!,
                  style: const TextStyle(color: BrandColors.error, fontWeight: FontWeight.bold),
                ),
              ],

              const SizedBox(height: 24),
              AppButton(
                text: _isOpening ? 'جاري الفتح...' : 'فتح الوردية الآن',
                onPressed: _isOpening ? null : _openShift,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActiveShiftView(Shift shift) {
    final summaryAsync = ref.watch(activeShiftSummaryProvider);
    final movementsAsync = ref.watch(activeShiftMovementsProvider);
    final isOver24hAsync = ref.watch(activeShiftOver24hProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 24 Hour Warning Banner
          if (isOver24hAsync.value == true) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: BrandColors.warningContainer,
                borderRadius: BorderRadius.circular(BrandRadii.card),
                border: Border.all(color: BrandColors.brandAmber),
              ),
              child: const Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: BrandColors.warning, size: 24),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'تنبيه: الوردية مفتوحة من أكثر من 24 ساعة! يفضل إغلاقها ومراجعة الدرج.',
                      style: TextStyle(color: BrandColors.onWarningContainer, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Shift status overview card
          Card(
            elevation: 0,
            color: BrandColors.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(BrandRadii.card),
              side: const BorderSide(color: BrandColors.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: BrandColors.brandGreen.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.lock_open, color: BrandColors.brandGreen, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'وردية رقم #${shift.id}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: BrandColors.success.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'مفتوحة حالياً',
                                style: TextStyle(color: BrandColors.success, fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'فُتحت في: ${_formatDate(shift.openedAt)}',
                          style: const TextStyle(color: BrandColors.onSurfaceVariant, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // KPI Cards Grid
          summaryAsync.when(
            loading: () => const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())),
            error: (e, _) => Text('تعذر حساب الإجماليات: $e'),
            data: (summary) {
              if (summary == null) return const SizedBox.shrink();
              return Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _buildKpiCard(
                          title: 'النقدية المتوقعة في الدرج',
                          amount: Money(summary.expectedCash).format(),
                          icon: Icons.account_balance_wallet,
                          color: BrandColors.brandGreen,
                          isHighlight: true,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildKpiCard(
                          title: 'المبيعات النقدية',
                          amount: Money(summary.cashSalesTotal).format(),
                          icon: Icons.point_of_sale,
                          color: BrandColors.ink,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildKpiCard(
                          title: 'بداية الوردية',
                          amount: Money(summary.openingCash).format(),
                          icon: Icons.start,
                          color: BrandColors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildKpiCard(
                          title: 'المصروفات والمسحوبات',
                          amount: Money(summary.outgoingTotal).format(),
                          icon: Icons.arrow_upward,
                          color: BrandColors.error,
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),

          // Action Buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.add_card),
                  label: const Text('تسجيل حركة نقدية'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: BrandColors.brandGreen,
                    side: const BorderSide(color: BrandColors.brandGreen),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () => CashMovementSheet.show(context, shift.id),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.lock_outline),
                  label: const Text('إغلاق الوردية'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: BrandColors.error,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () => CloseShiftSheet.show(context, shift),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Cash movements list header
          const Text(
            'حركات النقدية المسجلة في الوردية',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: BrandColors.ink),
          ),
          const SizedBox(height: 8),

          movementsAsync.when(
            loading: () => const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())),
            error: (e, _) => Text('حدث خطأ: $e'),
            data: (movements) {
              if (movements.isEmpty) {
                return Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: BrandColors.card,
                    borderRadius: BorderRadius.circular(BrandRadii.card),
                    border: Border.all(color: BrandColors.outlineVariant),
                  ),
                  child: const Center(
                    child: Text(
                      'لا توجد حركات نقدية (مصروفات أو إيداعات) في هذه الوردية بعد.',
                      style: TextStyle(color: BrandColors.onSurfaceVariant),
                    ),
                  ),
                );
              }

              return ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: movements.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final mov = movements[index];
                  final isOut = mov.type != 'deposit';

                  return Card(
                    elevation: 0,
                    color: BrandColors.card,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(BrandRadii.card),
                      side: const BorderSide(color: BrandColors.outlineVariant),
                    ),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: (isOut ? BrandColors.error : BrandColors.success).withValues(alpha: 0.12),
                        child: Icon(
                          isOut ? Icons.arrow_upward : Icons.arrow_downward,
                          color: isOut ? BrandColors.error : BrandColors.success,
                          size: 20,
                        ),
                      ),
                      title: Text(mov.reason, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        '${_formatDate(mov.createdAt)} · ${_translateType(mov.type)}',
                        style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                      ),
                      trailing: Text(
                        '${isOut ? '-' : '+'}${Money(mov.amount).format()}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: isOut ? BrandColors.error : BrandColors.success,
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildKpiCard({
    required String title,
    required String amount,
    required IconData icon,
    required Color color,
    bool isHighlight = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isHighlight ? BrandColors.brandGreen.withValues(alpha: 0.08) : BrandColors.card,
        borderRadius: BorderRadius.circular(BrandRadii.card),
        border: Border.all(
          color: isHighlight ? BrandColors.brandGreen : BrandColors.outlineVariant,
          width: isHighlight ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            amount,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  String _translateType(String type) {
    switch (type) {
      case 'expense':
        return 'مصروف';
      case 'withdrawal':
        return 'مسحوبات';
      case 'deposit':
        return 'إيداع فكة';
      case 'supplier_payment':
        return 'سداد مورد';
      default:
        return type;
    }
  }

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '${local.year}/${local.month}/${local.day} $h:$m';
  }
}
