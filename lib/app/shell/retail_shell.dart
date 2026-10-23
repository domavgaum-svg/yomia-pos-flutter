import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/widgets/app_scaffold.dart';
import '../theme/app_theme.dart';

class RetailShell extends StatelessWidget {
  const RetailShell({
    required this.navigationShell,
    super.key,
    this.hasOpenShift = true,
  });

  final StatefulNavigationShell navigationShell;
  final bool hasOpenShift;

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      shiftChip: _buildShiftChip(context),
      actions: [
        IconButton(
          icon: const Icon(Icons.lock_outline),
          tooltip: 'قفل التطبيق',
          onPressed: () => context.go('/lock'),
        ),
      ],
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.point_of_sale_outlined),
            selectedIcon: Icon(Icons.point_of_sale),
            label: 'بيع',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'المنتجات',
          ),
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'لوحة المتابعة',
          ),
          NavigationDestination(
            icon: Icon(Icons.more_horiz),
            selectedIcon: Icon(Icons.more_horiz),
            label: 'المزيد',
          ),
        ],
      ),
    );
  }

  Widget _buildShiftChip(BuildContext context) {
    return InkWell(
      onTap: () {
        // Will navigate to shift details in Phase 3
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: hasOpenShift
              ? AppColors.primaryContainer
              : AppColors.danger.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: hasOpenShift ? AppColors.primary : AppColors.danger,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasOpenShift ? Icons.check_circle : Icons.warning_amber_rounded,
              size: 16,
              color: hasOpenShift ? AppColors.onPrimaryContainer : AppColors.danger,
            ),
            const SizedBox(width: 6),
            Text(
              hasOpenShift
                  ? 'وردية مفتوحة · 0.00 ج.م'
                  : 'لا توجد وردية — افتح وردية',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: hasOpenShift
                    ? AppColors.onPrimaryContainer
                    : AppColors.danger,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
