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

class CategoryFormSheet extends ConsumerStatefulWidget {
  const CategoryFormSheet({
    super.key,
    this.categoryWithCount,
  });

  final CategoryWithCount? categoryWithCount;

  bool get isEditing => categoryWithCount != null;

  @override
  ConsumerState<CategoryFormSheet> createState() => _CategoryFormSheetState();
}

class _CategoryFormSheetState extends ConsumerState<CategoryFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _sortOrderController;
  late bool _isActive;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final cat = widget.categoryWithCount?.category;
    _nameController = TextEditingController(text: cat?.name ?? '');
    _sortOrderController =
        TextEditingController(text: (cat?.sortOrder ?? 0).toString());
    _isActive = cat?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _sortOrderController.dispose();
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
      final sortOrder = int.tryParse(_sortOrderController.text.trim()) ?? 0;

      if (widget.isEditing) {
        await catalogService.updateCategory(
          userRole: role,
          id: widget.categoryWithCount!.id,
          name: _nameController.text.trim(),
          sortOrder: sortOrder,
          isActive: _isActive,
          userId: currentUser?.id,
        );
      } else {
        await catalogService.createCategory(
          userRole: role,
          name: _nameController.text.trim(),
          sortOrder: sortOrder,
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
                  widget.isEditing ? Icons.edit_outlined : Icons.category_outlined,
                  color: BrandColors.brandGreen,
                ),
                const SizedBox(width: 8),
                Text(
                  widget.isEditing ? l10n.editCategory : l10n.addCategory,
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
                labelText: l10n.categoryName,
                hintText: 'مثال: مشروبات، ألبان، منظفات',
                prefixIcon: const Icon(Icons.label_outline),
                border: const OutlineInputBorder(),
              ),
              autofocus: true,
              validator: (val) {
                final text = val?.trim() ?? '';
                if (text.isEmpty) return 'اسم القسم مطلوب';
                if (text.length > 120) return 'يجب ألا يتجاوز 120 حرفاً';
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _sortOrderController,
              decoration: InputDecoration(
                labelText: l10n.sortOrder,
                hintText: '0',
                prefixIcon: const Icon(Icons.sort),
                border: const OutlineInputBorder(),
                helperText: 'الأقسام ذات الترتيب الأصغر تظهر أولاً',
              ),
              keyboardType: TextInputType.number,
            ),
            if (widget.isEditing) ...[
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.active),
                subtitle: Text(
                  _isActive
                      ? 'القسم متاح في قائمة المنتجات'
                      : 'القسم معطل ولن يظهر في الإضافة الجديدة',
                ),
                value: _isActive,
                onChanged: (val) => setState(() => _isActive = val),
              ),
            ],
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
