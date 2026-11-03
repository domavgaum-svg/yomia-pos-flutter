import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/brand_tokens.dart';
import '../auth/auth_providers.dart';
import '../db/app_database.dart';
import 'app_button.dart';

/// Modal dialog prompting for a manager/owner PIN to authorize privileged actions
/// (e.g. credit limit override, cashier discount override, void invoice, etc.).
class SupervisorPinDialog extends ConsumerStatefulWidget {
  const SupervisorPinDialog({
    required this.title,
    required this.message,
    super.key,
  });

  final String title;
  final String message;

  /// Shows the dialog and returns the authorized supervisor [User], or `null` if cancelled.
  static Future<User?> show(
    BuildContext context, {
    required String title,
    required String message,
  }) {
    return showDialog<User>(
      context: context,
      barrierDismissible: false,
      builder: (_) => SupervisorPinDialog(
        title: title,
        message: message,
      ),
    );
  }

  @override
  ConsumerState<SupervisorPinDialog> createState() => _SupervisorPinDialogState();
}

class _SupervisorPinDialogState extends ConsumerState<SupervisorPinDialog> {
  final _pinController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _verifyPin() async {
    final pin = _pinController.text.trim();
    if (pin.isEmpty) {
      setState(() => _errorMessage = 'يرجى إدخال الرقم السري');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authService = ref.read(authServiceProvider);
      final supervisor = await authService.verifySupervisorPin(pin);

      if (!mounted) return;

      if (supervisor == null) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'رقم PIN غير صحيح أو لا يملك صلاحية مدير';
        });
        return;
      }

      Navigator.of(context).pop(supervisor);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'حدث خطأ: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.card),
      ),
      title: Row(
        children: [
          const Icon(
            Icons.lock_person_outlined,
            color: BrandColors.primary,
            size: 26,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: BrandColors.ink,
              ),
            ),
          ),
        ],
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.message,
              style: const TextStyle(
                fontSize: 13,
                color: BrandColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _pinController,
              keyboardType: TextInputType.number,
              obscureText: true,
              autofocus: true,
              maxLength: 6,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                letterSpacing: 8,
              ),
              decoration: InputDecoration(
                labelText: 'رقم PIN للمدير',
                counterText: '',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(BrandRadii.input),
                ),
                prefixIcon: const Icon(Icons.key_outlined),
              ),
              onFieldSubmitted: (_) => _verifyPin(),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                style: const TextStyle(
                  color: BrandColors.error,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(null),
          child: const Text('إلغاء'),
        ),
        SizedBox(
          width: 110,
          child: AppButton(
            text: 'تأكيد',
            isLoading: _isLoading,
            onPressed: _verifyPin,
          ),
        ),
      ],
    );
  }
}
