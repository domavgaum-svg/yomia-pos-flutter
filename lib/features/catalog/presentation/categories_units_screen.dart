import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/brand_tokens.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/permission.dart';
import '../../../core/auth/permission_service.dart';
import '../../../core/auth/role.dart';
import '../../../core/errors/error_presenter.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../l10n/app_localizations.dart';
import '../data/catalog_providers.dart';
import '../domain/models/catalog_models.dart';
import 'widgets/category_form_sheet.dart';
import 'widgets/unit_form_sheet.dart';

class CategoriesUnitsScreen extends ConsumerStatefulWidget {
  const CategoriesUnitsScreen({super.key});

  @override
  ConsumerState<CategoriesUnitsScreen> createState() =>
      _CategoriesUnitsScreenState();
}

class _CategoriesUnitsScreenState extends ConsumerState<CategoriesUnitsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _openAddCategorySheet(BuildContext context) {
    showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(BrandRadii.bottomSheet)),
      ),
      builder: (_) => const CategoryFormSheet(),
    );
  }

  void _openEditCategorySheet(BuildContext context, CategoryWithCount item) {
    showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(BrandRadii.bottomSheet)),
      ),
      builder: (_) => CategoryFormSheet(categoryWithCount: item),
    );
  }

  void _openAddUnitSheet(BuildContext context) {
    showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(BrandRadii.bottomSheet)),
      ),
      builder: (_) => const UnitFormSheet(),
    );
  }

  void _openEditUnitSheet(BuildContext context, UnitWithCount item) {
    showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(BrandRadii.bottomSheet)),
      ),
      builder: (_) => UnitFormSheet(unitWithCount: item),
    );
  }

  Future<void> _toggleCategoryActive(CategoryWithCount item) async {
    final currentUser = ref.read(currentUserProvider);
    final role = currentUser != null
        ? UserRole.fromValue(currentUser.role)
        : UserRole.cashier;

    try {
      final service = ref.read(catalogServiceProvider);
      await service.toggleCategoryStatus(
        userRole: role,
        id: item.id,
        isActive: !item.isActive,
        userId: currentUser?.id,
      );
    } catch (e) {
      if (mounted) {
        ErrorPresenter.showErrorSnackBar(context, e);
      }
    }
  }

  Future<void> _deleteCategory(CategoryWithCount item) async {
    final l10n = AppLocalizations.of(context)!;

    if (item.productCount > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'لا يمكن حذف قسم يحتوي على منتجات مسجلة (${item.productCount} منتج). يمكنك إلغاء تفعيله بدلاً من ذلك.',
          ),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
      return;
    }

    final confirmed = await ConfirmDialog.show(
      context,
      title: l10n.delete,
      message: 'هل أنت متأكد من حذف قسم "${item.name}"؟',
      confirmLabel: l10n.delete,
      isDestructive: true,
    );

    if (confirmed != true) return;

    final currentUser = ref.read(currentUserProvider);
    final role = currentUser != null
        ? UserRole.fromValue(currentUser.role)
        : UserRole.cashier;

    try {
      final service = ref.read(catalogServiceProvider);
      await service.deleteCategory(
        userRole: role,
        id: item.id,
        userId: currentUser?.id,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم حذف قسم "${item.name}" بنجاح')),
        );
      }
    } catch (e) {
      if (mounted) {
        ErrorPresenter.showErrorSnackBar(context, e);
      }
    }
  }

  Future<void> _deleteUnit(UnitWithCount item) async {
    final l10n = AppLocalizations.of(context)!;

    if (item.isSystem) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.cannotDeleteSystemUnit),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
      return;
    }

    if (item.productCount > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'لا يمكن حذف وحدة قياس مستخدمة في (${item.productCount} منتج)',
          ),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
      return;
    }

    final confirmed = await ConfirmDialog.show(
      context,
      title: l10n.delete,
      message: 'هل أنت متأكد من حذف وحدة القياس "${item.name}"؟',
      confirmLabel: l10n.delete,
      isDestructive: true,
    );

    if (confirmed != true) return;

    final currentUser = ref.read(currentUserProvider);
    final role = currentUser != null
        ? UserRole.fromValue(currentUser.role)
        : UserRole.cashier;

    try {
      final service = ref.read(catalogServiceProvider);
      await service.deleteUnit(
        userRole: role,
        id: item.id,
        userId: currentUser?.id,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم حذف وحدة القياس "${item.name}" بنجاح')),
        );
      }
    } catch (e) {
      if (mounted) {
        ErrorPresenter.showErrorSnackBar(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final currentUser = ref.watch(currentUserProvider);
    final role = currentUser != null
        ? UserRole.fromValue(currentUser.role)
        : UserRole.cashier;
    final canManage = const PermissionService().hasPermission(
      role: role,
      permission: Permission.manageCatalog,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.categoriesAndUnits),
        bottom: TabBar(
          controller: _tabController,
          labelColor: BrandColors.brandGreen,
          indicatorColor: BrandColors.brandGreen,
          tabs: [
            Tab(
              icon: const Icon(Icons.category_outlined),
              text: l10n.categories,
            ),
            Tab(
              icon: const Icon(Icons.straighten_outlined),
              text: l10n.units,
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _CategoriesTabView(
            canManage: canManage,
            onEdit: (item) => _openEditCategorySheet(context, item),
            onToggleActive: _toggleCategoryActive,
            onDelete: _deleteCategory,
            onAddFirst: () => _openAddCategorySheet(context),
          ),
          _UnitsTabView(
            canManage: canManage,
            onEdit: (item) => _openEditUnitSheet(context, item),
            onDelete: _deleteUnit,
            onAddFirst: () => _openAddUnitSheet(context),
          ),
        ],
      ),
      floatingActionButton: canManage
          ? FloatingActionButton.extended(
              key: const Key('add_catalog_item_fab'),
              backgroundColor: BrandColors.brandGreen,
              foregroundColor: Colors.white,
              onPressed: () {
                if (_tabController.index == 0) {
                  _openAddCategorySheet(context);
                } else {
                  _openAddUnitSheet(context);
                }
              },
              icon: const Icon(Icons.add),
              label: Text(
                _tabController.index == 0 ? l10n.addCategory : l10n.addUnit,
              ),
            )
          : null,
    );
  }
}

class _CategoriesTabView extends ConsumerWidget {
  const _CategoriesTabView({
    required this.canManage,
    required this.onEdit,
    required this.onToggleActive,
    required this.onDelete,
    required this.onAddFirst,
  });

  final bool canManage;
  final void Function(CategoryWithCount) onEdit;
  final void Function(CategoryWithCount) onToggleActive;
  final void Function(CategoryWithCount) onDelete;
  final VoidCallback onAddFirst;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final categoriesAsync = ref.watch(categoriesWithCountStreamProvider);

    return categoriesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, stack) => Center(
        child: Text(
          ErrorPresenter.toUserMessage(context, err),
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
      data: (categories) {
        if (categories.isEmpty) {
          return EmptyState(
            title: l10n.noCategories,
            description: 'قم بإضافة الأقسام لتصنيف وترتيب منتجاتك بسهولة',
            icon: Icons.category_outlined,
            actionLabel: canManage ? l10n.addCategory : null,
            onActionPressed: canManage ? onAddFirst : null,
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: 88,
          ),
          itemCount: categories.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final item = categories[index];
            final cat = item.category;

            return Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(BrandRadii.card),
                side: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: cat.isActive
                      ? BrandColors.brandGreen.withAlpha(25)
                      : Colors.grey.withAlpha(25),
                  foregroundColor: cat.isActive
                      ? BrandColors.brandGreen
                      : Colors.grey,
                  child: Text(
                    cat.name.isNotEmpty ? cat.name.characters.first : '#',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        cat.name,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: cat.isActive
                              ? null
                              : Theme.of(context).colorScheme.outline,
                          decoration: cat.isActive
                              ? null
                              : TextDecoration.lineThrough,
                        ),
                      ),
                    ),
                    if (!cat.isActive)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.grey.withAlpha(40),
                          borderRadius: BorderRadius.circular(BrandRadii.pill),
                        ),
                        child: Text(
                          l10n.inactive,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                  ],
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      Text(
                        '${item.productCount} منتج',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.outline,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'ترتيب: ${cat.sortOrder}',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.outline,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                trailing: canManage
                    ? PopupMenuButton<String>(
                        icon: const Icon(Icons.more_vert),
                        onSelected: (val) {
                          if (val == 'edit') onEdit(item);
                          if (val == 'toggle') onToggleActive(item);
                          if (val == 'delete') onDelete(item);
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                const Icon(Icons.edit_outlined, size: 20),
                                const SizedBox(width: 8),
                                Text(l10n.edit),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'toggle',
                            child: Row(
                              children: [
                                Icon(
                                  cat.isActive
                                      ? Icons.block_outlined
                                      : Icons.check_circle_outline,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Text(cat.isActive ? l10n.deactivate : l10n.activate),
                              ],
                            ),
                          ),
                          if (item.productCount == 0)
                            PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.delete_outline,
                                    size: 20,
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    l10n.delete,
                                    style: TextStyle(
                                      color:
                                          Theme.of(context).colorScheme.error,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      )
                    : null,
              ),
            );
          },
        );
      },
    );
  }
}

class _UnitsTabView extends ConsumerWidget {
  const _UnitsTabView({
    required this.canManage,
    required this.onEdit,
    required this.onDelete,
    required this.onAddFirst,
  });

  final bool canManage;
  final void Function(UnitWithCount) onEdit;
  final void Function(UnitWithCount) onDelete;
  final VoidCallback onAddFirst;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final unitsAsync = ref.watch(unitsWithCountStreamProvider);

    return unitsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, stack) => Center(
        child: Text(
          ErrorPresenter.toUserMessage(context, err),
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
      data: (units) {
        if (units.isEmpty) {
          return EmptyState(
            title: l10n.noUnits,
            description: 'قم بإضافة وحدات القياس لاستخدامها في بيع المنتجات',
            icon: Icons.straighten_outlined,
            actionLabel: canManage ? l10n.addUnit : null,
            onActionPressed: canManage ? onAddFirst : null,
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: 88,
          ),
          itemCount: units.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final item = units[index];
            final unit = item.unit;

            return Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(BrandRadii.card),
                side: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: unit.isSystem
                      ? BrandColors.brandGreen.withAlpha(25)
                      : BrandColors.brandAmber.withAlpha(25),
                  foregroundColor: unit.isSystem
                      ? BrandColors.brandGreen
                      : BrandColors.ink,
                  child: Icon(
                    unit.allowFraction ? Icons.scale : Icons.check_box_outline_blank,
                    size: 20,
                  ),
                ),
                title: Row(
                  children: [
                    Text(
                      unit.name,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(width: 8),
                    if (unit.isSystem)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: BrandColors.brandGreen.withAlpha(30),
                          borderRadius: BorderRadius.circular(BrandRadii.pill),
                        ),
                        child: Text(
                          l10n.systemUnit,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: BrandColors.brandGreen,
                          ),
                        ),
                      ),
                  ],
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: unit.allowFraction
                              ? Colors.blue.withAlpha(25)
                              : Colors.grey.withAlpha(25),
                          borderRadius: BorderRadius.circular(BrandRadii.pill),
                        ),
                        child: Text(
                          unit.allowFraction
                              ? l10n.fractionAllowed
                              : l10n.wholeUnitsOnly,
                          style: TextStyle(
                            fontSize: 12,
                            color: unit.allowFraction
                                ? Colors.blue[800]
                                : Colors.grey[700],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${item.productCount} منتج',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.outline,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                trailing: unit.isSystem
                    ? Tooltip(
                        message: l10n.cannotDeleteSystemUnit,
                        child: Icon(
                          Icons.lock_outline,
                          size: 20,
                          color: Theme.of(context).colorScheme.outline,
                        ),
                      )
                    : (canManage
                        ? PopupMenuButton<String>(
                            icon: const Icon(Icons.more_vert),
                            onSelected: (val) {
                              if (val == 'edit') onEdit(item);
                              if (val == 'delete') onDelete(item);
                            },
                            itemBuilder: (context) => [
                              PopupMenuItem(
                                value: 'edit',
                                child: Row(
                                  children: [
                                    const Icon(Icons.edit_outlined, size: 20),
                                    const SizedBox(width: 8),
                                    Text(l10n.edit),
                                  ],
                                ),
                              ),
                              if (item.productCount == 0)
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.delete_outline,
                                        size: 20,
                                        color:
                                            Theme.of(context).colorScheme.error,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        l10n.delete,
                                        style: TextStyle(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .error,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          )
                        : null),
              ),
            );
          },
        );
      },
    );
  }
}
