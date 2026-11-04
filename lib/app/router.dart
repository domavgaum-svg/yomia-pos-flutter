import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/auth/auth_providers.dart';
import '../core/settings/settings_keys.dart';
import '../core/settings/settings_providers.dart';
import '../core/widgets/brand_mark.dart';
import '../features/auth/presentation/lock_screen.dart';
import '../features/backup/presentation/backup_restore_screen.dart';
import '../features/catalog/presentation/categories_units_screen.dart';
import '../features/catalog/presentation/product_csv_import_screen.dart';
import '../features/catalog/presentation/products_list_screen.dart';
import '../features/customers/presentation/customer_statement_screen.dart';
import '../features/customers/presentation/customers_list_screen.dart';
import '../features/customers/presentation/debts_overview_screen.dart';
import '../features/debug/presentation/scan_test_screen.dart';
import '../features/reports/presentation/dashboard_screen.dart';
import '../features/reports/presentation/end_of_day_screen.dart';
import '../features/reports/presentation/exceptions_report_screen.dart';
import '../features/reports/presentation/wholesale_reports_screen.dart';
import '../features/sales/domain/models/invoice_with_details.dart';
import '../features/sales/presentation/invoices_screen.dart';
import '../features/sales/presentation/returns_screen.dart';
import '../features/sales/presentation/sale_screen.dart';
import '../features/sales/presentation/wholesale_invoice_screen.dart';
import '../features/settings/presentation/settings_features_screen.dart';
import '../features/setup/presentation/setup_screen.dart';
import '../features/shifts/presentation/shift_screen.dart';
import '../features/shifts/presentation/widgets/shift_guard_widget.dart';
import '../features/stock/data/stock_providers.dart';
import '../features/stock/presentation/counts/stock_count_detail_screen.dart';
import '../features/stock/presentation/counts/stock_count_review_screen.dart';
import '../features/stock/presentation/counts/stock_counting_screen.dart';
import '../features/stock/presentation/counts/stock_counts_list_screen.dart';
import '../features/stock/presentation/receipts/goods_receipt_screen.dart';
import '../features/stock/presentation/receipts/receipt_detail_screen.dart';
import '../features/stock/presentation/receipts/receipts_list_screen.dart';
import '../features/stock/presentation/stock_overview_screen.dart';
import '../features/suppliers/presentation/suppliers_screen.dart';
import '../features/users/presentation/users_screen.dart';
import 'shell/retail_shell.dart';
import 'theme/brand_tokens.dart';

class AppState {
  const AppState({
    required this.setupCompleted,
    required this.isAuthenticated,
  });

  final bool setupCompleted;
  final bool isAuthenticated;
}

final appStateProvider = Provider<AppState>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  ref.watch(settingsStreamProvider);
  ref.watch(featureFlagsStreamProvider);
  final currentUser = ref.watch(currentUserProvider);
  final isSetup = repo.getBool(SettingsKeys.setupCompleted);

  return AppState(
    setupCompleted: isSetup,
    isAuthenticated: currentUser != null,
  );
});

final routerProvider = Provider<GoRouter>((ref) {
  final appState = ref.watch(appStateProvider);

  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      final isSetup = state.matchedLocation == '/setup';
      final isLock = state.matchedLocation == '/lock';

      // 1. Not set up yet -> must go to setup wizard
      if (!appState.setupCompleted) {
        return isSetup ? null : '/setup';
      }

      // 2. Setup completed, but trying to access setup -> redirect away
      if (isSetup) {
        return appState.isAuthenticated ? '/' : '/lock';
      }

      // 3. Not authenticated -> must go to lock screen
      if (!appState.isAuthenticated) {
        return isLock ? null : '/lock';
      }

      // 4. Authenticated, but on lock screen -> redirect to home
      if (isLock) {
        return '/';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/setup',
        builder: (context, state) => const SetupScreen(),
      ),
      GoRoute(
        path: '/lock',
        builder: (context, state) => const LockScreen(),
      ),
      GoRoute(
        path: '/users',
        builder: (context, state) => const UsersScreen(),
      ),
      GoRoute(
        path: '/categories-units',
        builder: (context, state) => const CategoriesUnitsScreen(),
      ),
      GoRoute(
        path: '/debug/scan-test',
        builder: (context, state) => const ScanTestScreen(),
      ),
      GoRoute(
        path: '/stock',
        builder: (context, state) => const StockOverviewScreen(),
      ),
      GoRoute(
        path: '/stock/counts',
        builder: (context, state) => const StockCountsListScreen(),
      ),
      GoRoute(
        path: '/stock/counts/:id',
        builder: (context, state) {
          final id = int.parse(state.pathParameters['id']!);
          return StockCountingScreen(countId: id);
        },
      ),
      GoRoute(
        path: '/stock/counts/:id/review',
        builder: (context, state) {
          final id = int.parse(state.pathParameters['id']!);
          return StockCountReviewScreen(countId: id);
        },
      ),
      GoRoute(
        path: '/stock/counts/:id/detail',
        builder: (context, state) {
          final id = int.parse(state.pathParameters['id']!);
          return StockCountDetailScreen(countId: id);
        },
      ),
      GoRoute(
        path: '/shift',
        builder: (context, state) => const ShiftScreen(),
      ),
      GoRoute(
        path: '/invoices',
        builder: (context, state) => const InvoicesScreen(),
      ),
      GoRoute(
        path: '/returns',
        builder: (context, state) {
          final extra = state.extra as InvoiceWithDetails?;
          return ReturnsScreen(initialInvoice: extra);
        },
      ),
      GoRoute(
        path: '/products/import',
        builder: (context, state) => const ProductCsvImportScreen(),
      ),
      GoRoute(
        path: '/end-of-day',
        builder: (context, state) => const EndOfDayScreen(),
      ),
      GoRoute(
        path: '/reports/wholesale',
        builder: (context, state) => const WholesaleReportsScreen(),
      ),
      GoRoute(
        path: '/reports/exceptions',
        builder: (context, state) => const ExceptionsReportScreen(),
      ),
      GoRoute(
        path: '/backup',
        builder: (context, state) => const BackupRestoreScreen(),
      ),
      GoRoute(
        path: '/wholesale-invoice',
        builder: (context, state) => const ShiftGuardWidget(
          child: WholesaleInvoiceScreen(),
        ),
      ),
      GoRoute(
        path: '/settings/features',
        builder: (context, state) => const SettingsFeaturesScreen(),
      ),
      GoRoute(
        path: '/customers',
        builder: (context, state) => const CustomersListScreen(),
        routes: [
          GoRoute(
            path: 'debts',
            builder: (context, state) => const DebtsOverviewScreen(),
          ),
          GoRoute(
            path: ':id/statement',
            builder: (context, state) {
              final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
              return CustomerStatementScreen(customerId: id);
            },
          ),
        ],
      ),
      GoRoute(
        path: '/suppliers',
        builder: (context, state) => const SuppliersScreen(),
      ),
      GoRoute(
        path: '/stock/receipts',
        builder: (context, state) {
          final supId = int.tryParse(state.uri.queryParameters['supplierId'] ?? '');
          return ReceiptsListScreen(supplierId: supId);
        },
        routes: [
          GoRoute(
            path: 'new',
            builder: (context, state) {
              final supId = int.tryParse(state.uri.queryParameters['supplierId'] ?? '');
              return GoodsReceiptScreen(initialSupplierId: supId);
            },
          ),
          GoRoute(
            path: ':id',
            builder: (context, state) {
              final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
              return ReceiptDetailScreen(receiptId: id);
            },
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return RetailShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const ShiftGuardWidget(
                  child: ActiveSaleScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/products',
                builder: (context, state) => const ProductsListScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/dashboard',
                builder: (context, state) => const DashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/more',
                builder: (context, state) => const MorePlaceholderScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/shell-customers',
                builder: (context, state) => const CustomersListScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/shell-stock',
                builder: (context, state) => const StockOverviewScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

class MorePlaceholderScreen extends ConsumerWidget {
  const MorePlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stockSummaryAsync = ref.watch(stockSummaryStreamProvider);
    final flags = ref.watch(currentFeatureFlagsProvider);
    final totalAlerts = flags.lowStockAlerts
        ? (stockSummaryAsync.value?.lowStockCount ?? 0) +
            (stockSummaryAsync.value?.negativeStockCount ?? 0)
        : 0;

    return Scaffold(
      appBar: AppBar(title: const Text('المزيد')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            leading: const Icon(Icons.receipt_long_outlined),
            title: const Text('سجل الفواتير'),
            subtitle: const Text('عرض الفواتير السابقة وإعادة الطباعة والمشاركة'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => context.push('/invoices'),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.assignment_return_outlined),
            title: const Text('مرتجع المبيعات'),
            subtitle: const Text('إرجاع أصناف من فاتورة سابقة وتحديث المخزن والدرج'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => context.push('/returns'),
          ),
          const Divider(),
          if (flags.customersEnabled || flags.isWholesale) ...[
            ListTile(
              leading: const Icon(Icons.people_alt_outlined),
              title: const Text('العملاء وحسابات الآجل'),
              subtitle: const Text('دليل العملاء، مديونيات البيع الآجل والحد الائتماني'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () => context.push('/customers'),
            ),
            const Divider(),
          ],
          ListTile(
            leading: const Icon(Icons.point_of_sale_outlined),
            title: const Text('إدارة الوردية والدرج'),
            subtitle: const Text('فتح وإغلاق الوردية، تسجيل المصروفات وحساب الدرج'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => context.push('/shift'),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.event_available_outlined),
            title: const Text('نهاية اليوم'),
            subtitle: const Text('قائمة التحقق، إغلاق الورديات، النسخ الاحتياطي وتقرير اليوم'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => context.push('/end-of-day'),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.analytics_outlined),
            title: const Text('تقارير الجملة والأرباح'),
            subtitle: const Text('مبيعات العملاء، أرباح الأصناف، التوريدات ورأس المال'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => context.push('/reports/wholesale'),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.rule_folder_outlined),
            title: const Text('تقرير الاستثناءات والرقابة'),
            subtitle: const Text('الفواتير الملغاة، المرتجعات، الخصومات وفروقات الخزينة'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => context.push('/reports/exceptions'),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.people_outline),
            title: const Text('إدارة المستخدمين'),
            subtitle: const Text('إضافة وتعديل الكاشير والمديرين'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => context.push('/users'),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.category_outlined),
            title: const Text('الأقسام ووحدات القياس'),
            subtitle: const Text('تصنيف المنتجات وتحديد وحدات البيع'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => context.push('/categories-units'),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.file_upload_outlined),
            title: const Text('استيراد المنتجات (ملف خارجي)'),
            subtitle: const Text('إدخال المنتجات والأسعار بكميات كبيرة دفعة واحدة'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => context.push('/products/import'),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.warehouse_outlined),
            title: const Text('المخزن وحركة البضاعة'),
            subtitle: const Text('أرصدة الأصناف، النواقص، تسوية وجرد المخزن'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (flags.lowStockAlerts && totalAlerts > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: BrandColors.warningContainer,
                      borderRadius: BorderRadius.circular(BrandRadii.pill),
                      border: Border.all(color: BrandColors.warning.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      '$totalAlerts نواقص',
                      style: const TextStyle(
                        fontSize: 11,
                        color: BrandColors.warning,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                const SizedBox(width: 4),
                const Icon(Icons.arrow_forward_ios, size: 16),
              ],
            ),
            onTap: () => context.push('/stock'),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.inventory_2_outlined),
            title: const Text('جرد المخزن'),
            subtitle: const Text('جرد كلي أو جزئي بالباركود وتسوية الفروقات'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => context.push('/stock/counts'),
          ),
          const Divider(),
          if (flags.stockReceiptsEnabled) ...[
            ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: const Text('أذونات استلام البضاعة'),
              subtitle: const Text('سجل استلام الشحنات وتحديث تكلفة المخزن'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () => context.push('/stock/receipts'),
            ),
            const Divider(),
          ],
          if (flags.suppliersEnabled) ...[
            ListTile(
              leading: const Icon(Icons.business_outlined),
              title: const Text('دليل الموردين'),
              subtitle: const Text('إدارة بيانات الموردين وسجل المشتريات'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () => context.push('/suppliers'),
            ),
            const Divider(),
          ],
          if (kDebugMode) ...[
            ListTile(
              leading: const Icon(Icons.qr_code_scanner),
              title: const Text('اختبار قارئ الباركود (تجريبي)'),
              subtitle: const Text('اختبار كاميرا الموبايل وقارئ USB/Bluetooth'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () => context.push('/debug/scan-test'),
            ),
            const Divider(),
          ],
          ListTile(
            leading: const Icon(Icons.tune_outlined),
            title: const Text('الميزات وأنماط العمل'),
            subtitle: const Text('التحويل بين التجزئة والجملة، فئات الأسعار والخصائص المتقدمة'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => context.push('/settings/features'),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.backup_outlined),
            title: const Text('النسخ الاحتياطي والاسترجاع'),
            subtitle: const Text('حفظ واسترجاع ومشاركة قاعدة البيانات'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => context.push('/backup'),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('عن تطبيق يومية'),
            subtitle: const Text('الإصدار v0.1.0+1 (النسخة التجريبية الأولى)'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () {
              showAboutDialog(
                context: context,
                applicationName: 'يومية / Yomia POS',
                applicationVersion: 'v0.1.0+1 (Pilot 1)',
                applicationIcon: const BrandMark(size: 48),
                applicationLegalese: 'تطبيق نقاط بيع ومخزون للمحلات والأنشطة التجارية في مصر.\nيعمل بالكامل بدون إنترنت (Offline-First).',
              );
            },
          ),
        ],
      ),
    );
  }
}

class ActiveSaleScreen extends ConsumerWidget {
  const ActiveSaleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flags = ref.watch(currentFeatureFlagsProvider);
    if (flags.isWholesale) {
      return const WholesaleInvoiceScreen();
    }
    return const SaleScreen();
  }
}
