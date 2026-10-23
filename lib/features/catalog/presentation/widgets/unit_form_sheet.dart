import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/errors/error_presenter.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../l10n/app_localizations.dart';
import '../../data/catalog_providers.dart';
import '../../domain/models/catalog_models.dart';

class UnitFormSheet extends ConsumerStatefulWidget {
  const UnitFormSheet({
    super.key,
    this.unitWithCount,
  });

  final UnitWithCount? unitWithCount;

  bool get isEditing => unitWithCount != null;

  @override
  ConsumerState<UnitFormSheet> createState() => _UnitFormSheetState();
}

class _UnitFormSheetState extends ConsumerState<UnitFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late bool _allowFraction;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final unit = widget.unitWithCount?.unit;
    _nameController = TextEditingController(text: unit?.name ?? '');
    _allowFraction = unit?.allowFraction ?? false;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final currentUser = ref.read(currentUserProvider);
    final role = currentUser != null
        ? UserRole.fromValue(currentUser.role)
        : UserRole.cashier;

    setState(() => _isLoading = true);

    try {
      final catalogService = ref.read(catalogServiceProvider);

      if (widget.isEditing) {
        await catalogService.updateUnit(
          userRole: role,
          id: widget.unitWithCount!.id,
          name: _nameController.text.trim(),
          allowFraction: _allowFraction,
          userId: currentUser?.id,
        );
      } else {
        await catalogService.createUnit(
          userRole: role,
          name: _nameController.text.trim(),
          allowFraction: _allowFraction,
          userId: currentUser?.id,
        );
      }

      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        ErrorPresenter.showErrorSnackBar(context, e);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 24,
        bottom: bottomInset + 24,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  widget.isEditing ? Icons.edit_outlined : Icons.straighten_outlined,
                  color: BrandColors.brandGreen,
                ),
                const SizedBox(width: 8),
                Text(
                  widget.isEditing ? l10n.editUnit : l10n.addUnit,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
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
            TextFormField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: l10n.unitName,
                hintText: 'مثال: شيكارة، طن، رول، باكت',
                prefixIcon: const Icon(Icons.label_outline),
                border: const OutlineInputBorder(),
              ),
              autofocus: true,
              validator: (val) {
                final text = val?.trim() ?? '';
                if (text.isEmpty) return 'اسم وحدة القياس مطلوب';
                if (text.length > 60) return 'يجب ألا يتجاوز 60 حرفاً';
                return null;
              },
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.allowFraction),
              subtitle: Text(l10n.allowFractionDesc),
              value: _allowFraction,
              onChanged: (val) => setState(() => _allowFraction = val),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
                    child: Text(l10n.cancel),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: AppButton(
                    text: l10n.save,
                    isLoading: _isLoading,
                    onPressed: _submit,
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
