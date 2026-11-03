import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/money/money.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../data/customer_providers.dart';
import '../../domain/models/customer_models.dart';

class CustomerQuickCreateSheet extends ConsumerStatefulWidget {
  const CustomerQuickCreateSheet({
    super.key,
    this.initialName,
    this.initialPhone,
  });

  final String? initialName;
  final String? initialPhone;

  static Future<CustomerWithBalance?> show(
    BuildContext context, {
    String? initialName,
    String? initialPhone,
  }) {
    return showAppSheet<CustomerWithBalance>(
      context: context,
      title: 'إضافة عميل سريع',
      builder: (_) => CustomerQuickCreateSheet(
        initialName: initialName,
        initialPhone: initialPhone,
      ),
    );
  }

  @override
  ConsumerState<CustomerQuickCreateSheet> createState() =>
      _CustomerQuickCreateSheetState();
}

class _CustomerQuickCreateSheetState
    extends ConsumerState<CustomerQuickCreateSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _creditLimitController;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName ?? '');
    _phoneController = TextEditingController(text: widget.initialPhone ?? '');
    _creditLimitController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _creditLimitController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final currentUser = ref.read(currentUserProvider);
    if (currentUser == null) return;

    setState(() => _isLoading = true);

    try {
      Money? creditLimit;
      final limitText = _creditLimitController.text.trim();
      if (limitText.isNotEmpty) {
        creditLimit = Money.fromInput(limitText);
      }

      final service = ref.read(customerServiceProvider);
      final created = await service.quickCreate(
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim().isNotEmpty
            ? _phoneController.text.trim()
            : null,
        creditLimit: creditLimit,
        operator: currentUser,
      );

      if (mounted) {
        Navigator.of(context).pop(created);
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'إضافة عميل سريع',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: BrandColors.ink,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nameController,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'اسم العميل *',
                hintText: 'مثال: محمد مصطفى',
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
            const SizedBox(height: 12),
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
            const SizedBox(height: 12),
            TextFormField(
              controller: _creditLimitController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'الحد الائتماني (اختياري)',
                hintText: '0.00',
                suffixText: 'ج.م',
                prefixIcon: Icon(Icons.credit_score_outlined),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            AppButton(
              text: 'إضافة العميل وتحديده',
              onPressed: _isLoading ? null : _submit,
              isLoading: _isLoading,
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
