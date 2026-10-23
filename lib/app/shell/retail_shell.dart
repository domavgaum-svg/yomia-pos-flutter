import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_providers.dart';
import '../../core/widgets/app_scaffold.dart';
import '../theme/app_theme.dart';

class RetailShell extends ConsumerWidget {
  const RetailShell({
    required this.navigationShell,
    super.key,
    this.hasOpenShift = true,
  });

  final StatefulNavigationShell navigationShell;
  final bool hasOpenShift;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentUser = ref.watch(currentUserProvider);

    return AppScaffold(
      title: currentUser != null ? 'كاشير · ${currentUser.name}' : null,
      shiftChip: _buildShiftChip(context),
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
    if (hasOpenShift) {
      return ActionChip(
        avatar: const Icon(Icons.access_time, size: 16, color: AppColors.primary),
        label: const Text(
          'وردية مفتوحة',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: AppColors.primary,
          ),
        ),
        backgroundColor: AppColors.primary.withValues(alpha: 0.1),
        side: const BorderSide(color: AppColors.primary, width: 0.8),
        onPressed: () {
          // Navigate to Shift screen
        },
      );
    } else {
      return ActionChip(
        avatar: const Icon(Icons.warning_amber_rounded, size: 16, color: AppColors.danger),
        label: const Text(
          'لا توجد وردية',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: AppColors.danger,
          ),
        ),
        backgroundColor: AppColors.danger.withValues(alpha: 0.1),
        side: const BorderSide(color: AppColors.danger, width: 0.8),
        onPressed: () {
          // Navigate to Open Shift
        },
      );
    }
  }
}
