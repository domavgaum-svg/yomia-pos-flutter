import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/brand_tokens.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/role.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/money/money.dart';
import '../../../core/quantity/qty.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/money_text.dart';
import '../data/invoice_repository.dart';
import '../data/sales_providers.dart';
import '../domain/models/invoice_with_details.dart';
import '../domain/services/invoice_service.dart';

class ReturnsScreen extends ConsumerStatefulWidget {
  const ReturnsScreen({
    this.initialInvoice,
    super.key,
  });

  final InvoiceWithDetails? initialInvoice;

  @override
  ConsumerState<ReturnsScreen> createState() => _ReturnsScreenState();
}

class _ReturnsScreenState extends ConsumerState<ReturnsScreen> {
  final _searchController = TextEditingController();
  final _pinController = TextEditingController();

  InvoiceWithDetails? _selectedInvoice;
  List<ReturnableLine> _returnableLines = [];
  bool _isLoading = false;
  String? _errorMessage;

  // Key: invoiceItemId, Value: selected return qty in milli
  final Map<int, int> _selectedQtysMilli = {};
  // Key: invoiceItemId, Value: whether to restock into inventory
  final Map<int, bool> _restockMap = {};

  @override
  void initState() {
    super.initState();
    if (widget.initialInvoice != null) {
      _selectInvoice(widget.initialInvoice!);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _selectInvoice(InvoiceWithDetails details) async {
    setState(() {
      _selectedInvoice = details;
      _isLoading = true;
      _errorMessage = null;
      _selectedQtysMilli.clear();
      _restockMap.clear();
    });

    try {
      final invoiceRepo = ref.read(invoiceRepositoryProvider);
      final lines = await invoiceRepo.getReturnableLines(details.invoice.id);

      for (final line in lines) {
        _selectedQtysMilli[line.originalItem.id] = 0;
        _restockMap[line.originalItem.id] = true;
      }

      setState(() {
        _returnableLines = lines;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'فشل تحميل بيانات الأصناف المرتجعة: $e';
      });
    }
  }

  Future<void> _searchInvoice() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final invoiceRepo = ref.read(invoiceRepositoryProvider);
      final inv = await invoiceRepo.getInvoiceByNumber(query);
      if (inv == null) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'لم يتم العثور على فاتورة برقم "$query"';
        });
        return;
      }
      if (inv.type != 'sale') {
        setState(() {
          _isLoading = false;
          _errorMessage = 'لا يمكن عمل مرتجع على فاتورة ليست من نوع بيع';
        });
        return;
      }
      if (inv.status == 'voided') {
        setState(() {
          _isLoading = false;
          _errorMessage = 'هذه الفاتورة ملغاة ولا يمكن إرجاع أصناف منها';
        });
        return;
      }

      final details = await invoiceRepo.getInvoiceWithDetails(inv.id);
      if (details != null) {
        await _selectInvoice(details);
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'خطأ أثناء البحث عن الفاتورة: $e';
      });
    }
  }

  int _calculateLineRefund(ReturnableLine line, int returnQtyMilli) {
    if (returnQtyMilli <= 0) return 0;
    final orig = line.originalItem;
    final valBefore = Money.roundDiv(orig.lineTotal * returnQtyMilli, orig.qtyMilli);

    final inv = _selectedInvoice!.invoice;
    final int discountShare;
    if (inv.discountAmount > 0 && inv.subtotal > 0) {
      discountShare = Money.roundDiv(inv.discountAmount * valBefore, inv.subtotal);
    } else {
      discountShare = 0;
    }
    return valBefore - discountShare;
  }

  int get _totalRefundPiasters {
    if (_selectedInvoice == null) return 0;
    int total = 0;
    for (final line in _returnableLines) {
      final qty = _selectedQtysMilli[line.originalItem.id] ?? 0;
      total += _calculateLineRefund(line, qty);
    }
    return total;
  }

  bool get _hasSelection {
    return _selectedQtysMilli.values.any((q) => q > 0);
  }

  Future<void> _handleConfirmReturn() async {
    if (!_hasSelection || _selectedInvoice == null) return;

    final currentUser = ref.read(currentUserProvider);
    if (currentUser == null) return;

    final currentRole = UserRole.fromValue(currentUser.role);
    int? approverId;

    // Cashier requires manager approval PIN
    if (currentRole == UserRole.cashier) {
      final pin = await showDialog<String>(
        context: context,
        builder: (ctx) {
          final controller = TextEditingController();
          return AlertDialog(
            title: const Text('موافقة المدير على المرتجع'),
            content: TextField(
              controller: controller,
              obscureText: true,
              keyboardType: TextInputType.number,
              autofocus: true,
              maxLength: 6,
              decoration: const InputDecoration(
                labelText: 'أدخل PIN للمدير للموافقة *',
                prefixIcon: Icon(Icons.lock_person_outlined),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(null),
                child: const Text('إلغاء'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
                child: const Text('موافق'),
              ),
            ],
          );
        },
      );

      if (pin == null || pin.isEmpty) return;

      final authService = ref.read(authServiceProvider);
      final supervisor = await authService.verifySupervisorPin(pin);
      if (supervisor == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('رقم PIN غير صحيح أو ليس لديه صلاحية المدير'),
            backgroundColor: BrandColors.error,
          ),
        );
        return;
      }
      approverId = supervisor.id;
    }

    setState(() => _isLoading = true);

    try {
      final items = <ReturnItemInput>[];
      for (final line in _returnableLines) {
        final qty = _selectedQtysMilli[line.originalItem.id] ?? 0;
        if (qty > 0) {
          items.add(
            ReturnItemInput(
              invoiceItemId: line.originalItem.id,
              qtyMilli: qty,
              restock: _restockMap[line.originalItem.id] ?? true,
            ),
          );
        }
      }

      final invoiceService = ref.read(invoiceServiceProvider);
      final returnWithDetails = await invoiceService.createReturn(
        CreateReturnParams(
          originalInvoiceId: _selectedInvoice!.invoice.id,
          userId: currentUser.id,
          approverId: approverId,
          items: items,
        ),
      );

      if (!mounted) return;
      setState(() => _isLoading = false);

      // Show return success dialog with print option
      await _showReturnSuccessDialog(returnWithDetails);
    } on AppException catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: BrandColors.error),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('حدث خطأ أثناء عمل المرتجع: $e'), backgroundColor: BrandColors.error),
        );
      }
    }
  }

  Future<void> _showReturnSuccessDialog(InvoiceWithDetails returnDetails) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BrandRadii.card)),
          title: const Row(
            children: [
              Icon(Icons.check_circle_rounded, color: BrandColors.brandGreen, size: 28),
              SizedBox(width: 8),
              Text('تم عمل المرتجع بنجاح'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('رقم إشعار المرتجع: ${returnDetails.invoice.number}'),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Text('إجمالي المبلغ المسترد: '),
                  MoneyText(
                    piasters: returnDetails.invoice.total,
                    style: const TextStyle(fontWeight: FontWeight.bold, color: BrandColors.ink),
                  ),
                ],
              ),
              if (returnDetails.invoice.creditAmount > 0) ...[
                const SizedBox(height: 4),
                Text('تخفيض المديونية: ${Money(returnDetails.invoice.creditAmount).format()}'),
              ],
              if (returnDetails.invoice.paidAmount > 0) ...[
                const SizedBox(height: 4),
                Text('المبلغ النقدي المسترد: ${Money(returnDetails.invoice.paidAmount).format()}'),
              ],
            ],
          ),
          actions: [
            OutlinedButton.icon(
              icon: const Icon(Icons.share_rounded, size: 18),
              label: const Text('مشاركة الإيصال PDF'),
              onPressed: () {
                final receiptService = ref.read(receiptServiceProvider);
                receiptService.shareReceipt(details: returnDetails);
              },
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                context.pop();
              },
              child: const Text('تم والعودة'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'مرتجع المبيعات',
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Top Search / Invoice Header Bar
                _buildInvoiceHeader(),

                if (_errorMessage != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    color: BrandColors.error.withValues(alpha: 0.1),
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(color: BrandColors.error, fontSize: 13),
                    ),
                  ),

                // Returnable Items List
                Expanded(
                  child: _selectedInvoice == null
                      ? _buildEmptySearchState()
                      : _buildItemsList(),
                ),

                // Bottom Summary & Confirm Action
                if (_selectedInvoice != null) _buildBottomBar(),
              ],
            ),
    );
  }

  Widget _buildInvoiceHeader() {
    if (_selectedInvoice == null) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'ابحث برقم الفاتورة (مثال: INV-000001)...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () => _searchController.clear(),
                  ),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.button)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                onSubmitted: (_) => _searchInvoice(),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: _searchInvoice,
              child: const Text('بحث'),
            ),
          ],
        ),
      );
    }

    final inv = _selectedInvoice!.invoice;
    return Container(
      padding: const EdgeInsets.all(12),
      color: BrandColors.paper,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'فاتورة: ${inv.number}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: BrandColors.brandGreen.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'إجمالي: ${Money(inv.total).format()}',
                        style: const TextStyle(
                          color: BrandColors.brandGreen,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_selectedInvoice!.customer != null)
                  Text(
                    'العميل: ${_selectedInvoice!.customer!.name}',
                    style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                  ),
              ],
            ),
          ),
          TextButton.icon(
            icon: const Icon(Icons.change_circle_outlined, size: 18),
            label: const Text('تغيير الفاتورة'),
            onPressed: () {
              setState(() {
                _selectedInvoice = null;
                _returnableLines.clear();
                _selectedQtysMilli.clear();
                _restockMap.clear();
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildEmptySearchState() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.receipt_long_outlined, size: 56, color: BrandColors.onSurfaceVariant),
          SizedBox(height: 12),
          Text(
            'أدخل رقم الفاتورة للبدء في إجراء المرتجع',
            style: TextStyle(color: BrandColors.onSurfaceVariant, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildItemsList() {
    if (_returnableLines.isEmpty) {
      return const Center(
        child: Text('لا توجد بنود قابلة للإرجاع في هذه الفاتورة'),
      );
    }

    final allFullyReturned = _returnableLines.every((l) => l.remainingQtyMilli <= 0);
    if (allFullyReturned) {
      return Center(
        child: Container(
          margin: const EdgeInsets.all(20),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: BrandColors.brandAmber.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(BrandRadii.card),
            border: Border.all(color: BrandColors.brandAmber.withValues(alpha: 0.5)),
          ),
          child: const Text(
            'تم استرجاع كافة بنود هذه الفاتورة بالكامل مسبقاً. لا توجد بنود متبقية قابلة للإرجاع.',
            textAlign: TextAlign.center,
            style: TextStyle(color: BrandColors.ink, fontSize: 14, fontWeight: FontWeight.bold),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: _returnableLines.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final line = _returnableLines[index];
        final orig = line.originalItem;
        final selectedMilli = _selectedQtysMilli[orig.id] ?? 0;
        final isRestock = _restockMap[orig.id] ?? true;
        final selectedUnits = selectedMilli / 1000.0;
        final refundPiasters = _calculateLineRefund(line, selectedMilli);

        final isExhausted = line.remainingQtyMilli <= 0;

        return Card(
          elevation: selectedMilli > 0 ? 1.5 : 0.5,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BrandRadii.card),
            side: BorderSide(
              color: selectedMilli > 0 ? BrandColors.brandAmber : BrandColors.outlineVariant,
              width: selectedMilli > 0 ? 1.5 : 1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            orig.productName,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'المباع: ${Qty(orig.qtyMilli).format(orig.unitName)} • المسترجع مسبقاً: ${Qty(line.alreadyReturnedQtyMilli).format(orig.unitName)}',
                            style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                          ),
                          Text(
                            'المتاح للإرجاع: ${Qty(line.remainingQtyMilli).format(orig.unitName)}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isExhausted ? BrandColors.error : BrandColors.brandGreen,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (selectedMilli > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: BrandColors.brandAmber.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'المسترد: ${Money(refundPiasters).format()}',
                          style: const TextStyle(
                            color: BrandColors.brandAmber,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                const Divider(height: 1),
                const SizedBox(height: 8),

                // Controls row
                if (!isExhausted) ...[
                  Row(
                    children: [
                      const Text(
                        'الكمية المرتجعة:',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      // Decrement
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline),
                        color: selectedMilli > 0 ? BrandColors.brandGreen : BrandColors.onSurfaceVariant,
                        onPressed: selectedMilli > 0
                            ? () {
                                setState(() {
                                  final next = (selectedMilli - 1000).clamp(0, line.remainingQtyMilli);
                                  _selectedQtysMilli[orig.id] = next;
                                });
                              }
                            : null,
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: BrandColors.paper,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: BrandColors.outlineVariant),
                        ),
                        child: Text(
                          selectedUnits == selectedUnits.roundToDouble()
                              ? selectedUnits.toInt().toString()
                              : selectedUnits.toStringAsFixed(2),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                      // Increment
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline),
                        color: selectedMilli < line.remainingQtyMilli
                            ? BrandColors.brandGreen
                            : BrandColors.onSurfaceVariant,
                        onPressed: selectedMilli < line.remainingQtyMilli
                            ? () {
                                setState(() {
                                  final next = (selectedMilli + 1000).clamp(0, line.remainingQtyMilli);
                                  _selectedQtysMilli[orig.id] = next;
                                });
                              }
                            : null,
                      ),
                      // Quick max button
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _selectedQtysMilli[orig.id] = line.remainingQtyMilli;
                          });
                        },
                        child: const Text('الكل', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                  if (selectedMilli > 0) ...[
                    const SizedBox(height: 4),
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        isRestock ? 'إعادة القطع للمخزن (سليمة)' : 'تالفة (لن تُعاد للمخزن)',
                        style: TextStyle(
                          fontSize: 12,
                          color: isRestock ? BrandColors.ink : BrandColors.error,
                        ),
                      ),
                      value: isRestock,
                      onChanged: (val) {
                        setState(() {
                          _restockMap[orig.id] = val ?? true;
                        });
                      },
                    ),
                  ],
                ] else ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      'تم استرجاع كامل الكمية لهذا البند مسبقاً',
                      style: TextStyle(fontSize: 12, color: BrandColors.error),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomBar() {
    final total = _totalRefundPiasters;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: BrandColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            offset: const Offset(0, -3),
            blurRadius: 6,
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'إجمالي المسترد',
                  style: TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant),
                ),
                MoneyText(
                  piasters: total,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: BrandColors.brandAmber,
                  ),
                ),
              ],
            ),
            const Spacer(),
            SizedBox(
              width: 160,
              child: AppButton(
                text: 'تأكيد المرتجع',
                isLoading: _isLoading,
                onPressed: _hasSelection ? _handleConfirmReturn : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
