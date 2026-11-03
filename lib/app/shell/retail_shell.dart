import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_providers.dart';
import '../../core/settings/settings_keys.dart';
import '../../core/settings/settings_providers.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../features/sales/data/sales_providers.dart';
import '../../features/shifts/data/shift_providers.dart';
import '../../features/stock/data/stock_providers.dart';
import '../theme/app_theme.dart';

class _ShellDestination {
  const _ShellDestination({
    required this.branchIndex,
    required this.widget,
  });

  final int branchIndex;
  final NavigationDestination widget;
}

class RetailShell extends ConsumerWidget {
  const RetailShell({
    required this.navigationShell,
    super.key,
  });

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentUser = ref.watch(currentUserProvider);
    final settingsRepo = ref.watch(settingsRepositoryProvider);
    final openShiftAsync = ref.watch(openShiftStreamProvider);
    final hasOpen = openShiftAsync.value != null;
    final stockSummaryAsync = ref.watch(stockSummaryStreamProvider);
    final flags = ref.watch(currentFeatureFlagsProvider);
    final totalStockAlerts = flags.lowStockAlerts
        ? (stockSummaryAsync.value?.lowStockCount ?? 0) +
            (stockSummaryAsync.value?.negativeStockCount ?? 0)
        : 0;

    final businessName = settingsRepo.getString(SettingsKeys.businessName, defaultValue: 'يومية');

    final title = currentUser != null
        ? '$businessName · ${currentUser.name}'
        : businessName;

    final List<_ShellDestination> destinations = flags.isWholesale
        ? [
            const _ShellDestination(
              branchIndex: 0,
              widget: NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long),
                label: 'فاتورة',
              ),
            ),
            const _ShellDestination(
              branchIndex: 4,
              widget: NavigationDestination(
                icon: Icon(Icons.people_alt_outlined),
                selectedIcon: Icon(Icons.people_alt),
                label: 'العملاء',
              ),
            ),
            _ShellDestination(
              branchIndex: 5,
              widget: NavigationDestination(
                icon: Badge(
                  isLabelVisible: totalStockAlerts > 0,
                  label: Text('$totalStockAlerts'),
                  backgroundColor: BrandColors.warning,
                  textColor: Colors.white,
                  child: const Icon(Icons.warehouse_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: totalStockAlerts > 0,
                  label: Text('$totalStockAlerts'),
                  backgroundColor: BrandColors.warning,
                  textColor: Colors.white,
                  child: const Icon(Icons.warehouse),
                ),
                label: 'المخزن',
              ),
            ),
            const _ShellDestination(
              branchIndex: 2,
              widget: NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard),
                label: 'لوحة المتابعة',
              ),
            ),
            _ShellDestination(
              branchIndex: 3,
              widget: NavigationDestination(
                icon: Badge(
                  isLabelVisible: totalStockAlerts > 0,
                  label: Text('$totalStockAlerts'),
                  backgroundColor: BrandColors.warning,
                  textColor: Colors.white,
                  child: const Icon(Icons.more_horiz),
                ),
                selectedIcon: Badge(
                  isLabelVisible: totalStockAlerts > 0,
                  label: Text('$totalStockAlerts'),
                  backgroundColor: BrandColors.warning,
                  textColor: Colors.white,
                  child: const Icon(Icons.more_horiz),
                ),
                label: 'المزيد',
              ),
            ),
          ]
        : [
            const _ShellDestination(
              branchIndex: 0,
              widget: NavigationDestination(
                icon: Icon(Icons.point_of_sale_outlined),
                selectedIcon: Icon(Icons.point_of_sale),
                label: 'بيع',
              ),
            ),
            _ShellDestination(
              branchIndex: 1,
              widget: NavigationDestination(
                icon: Badge(
                  isLabelVisible: totalStockAlerts > 0,
                  label: Text('$totalStockAlerts'),
                  backgroundColor: BrandColors.warning,
                  textColor: Colors.white,
                  child: const Icon(Icons.inventory_2_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: totalStockAlerts > 0,
                  label: Text('$totalStockAlerts'),
                  backgroundColor: BrandColors.warning,
                  textColor: Colors.white,
                  child: const Icon(Icons.inventory_2),
                ),
                label: 'المنتجات',
              ),
            ),
            const _ShellDestination(
              branchIndex: 2,
              widget: NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard),
                label: 'لوحة المتابعة',
              ),
            ),
            _ShellDestination(
              branchIndex: 3,
              widget: NavigationDestination(
                icon: Badge(
                  isLabelVisible: totalStockAlerts > 0,
                  label: Text('$totalStockAlerts'),
                  backgroundColor: BrandColors.warning,
                  textColor: Colors.white,
                  child: const Icon(Icons.more_horiz),
                ),
                selectedIcon: Badge(
                  isLabelVisible: totalStockAlerts > 0,
                  label: Text('$totalStockAlerts'),
                  backgroundColor: BrandColors.warning,
                  textColor: Colors.white,
                  child: const Icon(Icons.more_horiz),
                ),
                label: 'المزيد',
              ),
            ),
          ];

    final currentBranch = navigationShell.currentIndex;
    final activeDestinationIndex =
        destinations.indexWhere((d) => d.branchIndex == currentBranch);
    final selectedBarIndex =
        activeDestinationIndex >= 0 ? activeDestinationIndex : 0;

    return AppScaffold(
      title: title,
      shiftChip: _buildShiftChip(context, hasOpen),
      actions: [
        IconButton(
          icon: const Icon(Icons.lock_outline),
          tooltip: 'قفل التطبيق',
          onPressed: () {
            ref.read(authServiceProvider).lock();
          },
        ),
      ],
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedBarIndex,
        onDestinationSelected: (barIndex) {
          final targetBranch = destinations[barIndex].branchIndex;
          if (targetBranch != 0) {
            ref.read(saleCameraExpandedProvider.notifier).setExpanded(false);
          }
          navigationShell.goBranch(
            targetBranch,
            initialLocation: targetBranch == currentBranch,
          );
        },
        destinations: destinations.map((d) => d.widget).toList(),
      ),
    );
  }

  Widget _buildShiftChip(BuildContext context, bool isOpen) {
    return InkWell(
      onTap: () => context.push('/shift'),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isOpen
              ? AppColors.primary.withValues(alpha: 0.12)
              : AppColors.warning.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isOpen ? AppColors.primary : AppColors.warning,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isOpen ? Icons.check_circle_outline : Icons.warning_amber_rounded,
              size: 14,
              color: isOpen ? AppColors.primary : AppColors.warning,
            ),
            const SizedBox(width: 4),
            Text(
              isOpen ? 'وردية مفتوحة' : 'لا توجد وردية',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: isOpen ? AppColors.primary : AppColors.warning,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
