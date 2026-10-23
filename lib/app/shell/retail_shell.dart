import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_providers.dart';
import '../../core/settings/settings_keys.dart';
import '../../core/settings/settings_providers.dart';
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
    final settingsRepo = ref.watch(settingsRepositoryProvider);
    final businessName = settingsRepo.getString(SettingsKeys.businessName, defaultValue: 'يومية');

    final title = currentUser != null
        ? '$businessName · ${currentUser.name}'
        : businessName;

    return AppScaffold(
      title: title,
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: hasOpenShift
            ? AppColors.primary.withValues(alpha: 0.12)
            : AppColors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasOpenShift ? AppColors.primary : AppColors.warning,
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            hasOpenShift ? Icons.check_circle_outline : Icons.warning_amber_rounded,
            size: 14,
            color: hasOpenShift ? AppColors.primary : AppColors.warning,
          ),
          const SizedBox(width: 4),
          Text(
            hasOpenShift ? 'وردية مفتوحة' : 'مفيش وردية',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: hasOpenShift ? AppColors.primary : AppColors.warning,
            ),
          ),
        ],
      ),
    );
  }
}
