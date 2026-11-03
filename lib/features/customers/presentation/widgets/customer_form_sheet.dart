import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/money/money.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../data/customer_providers.dart';
import '../../domain/models/customer_models.dart';

class CustomerFormSheet extends ConsumerStatefulWidget {
  const CustomerFormSheet({
    super.key,
    this.customerWithBalance,
  });

  final CustomerWithBalance? customerWithBalance;

  bool get isEditing => customerWithBalance != null;

  static Future<CustomerWithBalance?> show(
    BuildContext context, {
    CustomerWithBalance? customerWithBalance,
  }) {
    return showAppSheet<CustomerWithBalance>(
      context: context,
      fullHeight: true,
      builder: (_) => CustomerFormSheet(
        customerWithBalance: customerWithBalance,
      ),
    );
  }

  @override
  ConsumerState<CustomerFormSheet> createState() => _CustomerFormSheetState();
}

class _CustomerFormSheetState extends ConsumerState<CustomerFormSheet> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;
  late final TextEditingController _creditLimitController;
  late final TextEditingController _notesController;

  // Opening balance fields (Creation only, Manager+ only)
  bool _hasOpeningBalance = false;
  bool _openingBalanceIsDebt = true; // true = عليه (debt), false = له (credit)
  late final TextEditingController _openingBalanceController;
  late final TextEditingController _openingNoteController;

  late bool _isActive;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final item = widget.customerWithBalance;
    final c = item?.customer;

    _nameController = TextEditingController(text: c?.name ?? '');
    _phoneController = TextEditingController(text: c?.phone ?? '');
    _addressController = TextEditingController(text: c?.address ?? '');
    _creditLimitController = TextEditingController(
      text: c?.creditLimit != null
          ? (c!.creditLimit! / 100).toStringAsFixed(2)
          : '',
    );
    _notesController = TextEditingController(text: c?.notes ?? '');

    _openingBalanceController = TextEditingController();
    _openingNoteController =
        TextEditingController(text: 'رصيد افتتاحي من الدفتر القديم');

    _isActive = c?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _creditLimitController.dispose();
    _notesController.dispose();
    _openingBalanceController.dispose();
    _openingNoteController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final currentUser = ref.read(currentUserProvider);
    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يجب تسجيل الدخول أولاً')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final service = ref.read(customerServiceProvider);

      // Parse credit limit
      Money? creditLimit;
      final limitText = _creditLimitController.text.trim();
      if (limitText.isNotEmpty) {
        creditLimit = Money.fromInput(limitText);
      }

      // Parse opening balance (creation only)
      Money? openingBalance;
      if (!widget.isEditing && _hasOpeningBalance) {
        final balText = _openingBalanceController.text.trim();
        if (balText.isNotEmpty) {
          final rawMoney = Money.fromInput(balText);
          openingBalance =
              _openingBalanceIsDebt ? rawMoney : -rawMoney;
        }
      }

      final input = CustomerInput(
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim().isNotEmpty
            ? _phoneController.text.trim()
            : null,
        address: _addressController.text.trim().isNotEmpty
            ? _addressController.text.trim()
            : null,
        creditLimit: creditLimit,
        notes: _notesController.text.trim().isNotEmpty
            ? _notesController.text.trim()
            : null,
        isActive: _isActive,
        openingBalance: openingBalance,
        openingBalanceNote: _hasOpeningBalance
            ? _openingNoteController.text.trim()
            : null,
      );

      final CustomerWithBalance result;
      if (widget.isEditing) {
        result = await service.updateCustomer(
          widget.customerWithBalance!.id,
          input,
          operator: currentUser,
        );
      } else {
        result = await service.createCustomer(
          input,
          operator: currentUser,
        );
      }

      if (mounted) {
        Navigator.of(context).pop(result);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.isEditing
                  ? 'تم تحديث بيانات العميل بنجاح'
                  : 'تمت إضافة العميل بنجاح',
            ),
            backgroundColor: BrandColors.success,
          ),
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: BrandColors.error,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('حدث خطأ: $e'),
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
    final currentUser = ref.watch(currentUserProvider);
    final isManagerOrOwner = currentUser != null &&
        (UserRole.fromValue(currentUser.role) == UserRole.manager ||
            UserRole.fromValue(currentUser.role) == UserRole.owner);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
          widget.isEditing ? 'تعديل بيانات العميل' : 'إضافة عميل جديد',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          children: [
            // Name Field
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'اسم العميل *',
                hintText: 'مثال: محمد أحمد / محل الأمانة',
                prefixIcon: Icon(Icons.person_outline),
                border: OutlineInputBorder(),
              ),
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return 'اسم العميل مطلوب';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Phone Field
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.right,
              decoration: const InputDecoration(
                labelText: 'رقم الهاتف (اختياري)',
                hintText: '01xxxxxxxxx',
                prefixIcon: Icon(Icons.phone_outlined),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),

            // Address Field
            TextFormField(
              controller: _addressController,
              decoration: const InputDecoration(
                labelText: 'العنوان / المنطقة (اختياري)',
                hintText: 'مثال: شارع الجلاء، بجوار المسجد',
                prefixIcon: Icon(Icons.location_on_outlined),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),

            // Credit Limit Field
            TextFormField(
              controller: _creditLimitController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              enabled: isManagerOrOwner || !widget.isEditing,
              decoration: InputDecoration(
                labelText: 'الحد الائتماني المسموح به (ج.م)',
                hintText: '0.00 (اتركه فارغاً إذا كان بدون حد)',
                prefixIcon: const Icon(Icons.credit_score_outlined),
                suffixText: 'ج.م',
                helperText: !isManagerOrOwner && widget.isEditing
                    ? 'تعديل الحد الائتماني يتطلب صلاحية مدير'
                    : 'الحد الأقصى للمديونية قبل ظهور تحذير',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),

            // Notes Field
            TextFormField(
              controller: _notesController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'ملاحظات إضافية',
                hintText: 'أي تفاصيل خاصة بالعميل أو مواعيد السداد',
                prefixIcon: Icon(Icons.note_alt_outlined),
                border: OutlineInputBorder(),
              ),
            ),

            // Opening Balance Section (Only for new customers & Manager/Owner)
            if (!widget.isEditing && isManagerOrOwner) ...[
              const SizedBox(height: 16),
              Card(
                color: BrandColors.paper,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(BrandRadii.card),
                  side: BorderSide(
                    color: _hasOpeningBalance
                        ? BrandColors.primary
                        : BrandColors.outlineVariant,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'تسجيل رصيد سابق (دفتر قديم)',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: const Text(
                          'إذا كان للعميل حساب سابق قبل بدء العمل بالبرنامج',
                          style: TextStyle(fontSize: 12),
                        ),
                        value: _hasOpeningBalance,
                        onChanged: (val) {
                          setState(() => _hasOpeningBalance = val);
                        },
                      ),
                      if (_hasOpeningBalance) ...[
                        const Divider(),
                        const SizedBox(height: 8),
                        // Type toggle
                        SegmentedButton<bool>(
                          segments: const [
                            ButtonSegment(
                              value: true,
                              label: Text('عليه (مديونية سابقة)'),
                              icon: Icon(Icons.arrow_upward, size: 16),
                            ),
                            ButtonSegment(
                              value: false,
                              label: Text('له (رصيد دائن مقدماً)'),
                              icon: Icon(Icons.arrow_downward, size: 16),
                            ),
                          ],
                          selected: {_openingBalanceIsDebt},
                          onSelectionChanged: (set) {
                            setState(() => _openingBalanceIsDebt = set.first);
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _openingBalanceController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'مبلغ الرصيد الافتتاحي *',
                            hintText: '0.00',
                            suffixText: 'ج.م',
                            border: OutlineInputBorder(),
                          ),
                          validator: (val) {
                            if (_hasOpeningBalance &&
                                (val == null || val.trim().isEmpty)) {
                              return 'يرجى إدخال مبلغ الرصيد أو إلغاء الخيار';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _openingNoteController,
                          decoration: const InputDecoration(
                            labelText: 'بيان الرصيد',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],

            // Active status switch (Edit mode)
            if (widget.isEditing) ...[
              const SizedBox(height: 16),
              SwitchListTile(
                title: const Text(
                  'حالة العميل نشط',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  _isActive
                      ? 'العميل نشط ويمكن التعامل معه في البيع والآجل'
                      : 'العميل موقوف ولا يمكن فتح فواتير جديدة له',
                  style: const TextStyle(fontSize: 12),
                ),
                value: _isActive,
                onChanged: isManagerOrOwner
                    ? (val) => setState(() => _isActive = val)
                    : null,
              ),
            ],

            const SizedBox(height: 24),

            // Submit Button
            AppButton(
              text: widget.isEditing ? 'حفظ التعديلات' : 'إضافة العميل',
              onPressed: _isLoading ? null : _submit,
              isLoading: _isLoading,
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
