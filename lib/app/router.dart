import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/settings/settings_keys.dart';
import '../core/settings/settings_providers.dart';
import '../core/widgets/app_button.dart';
import '../core/widgets/empty_state.dart';
import '../features/setup/presentation/setup_screen.dart';
import 'shell/retail_shell.dart';

class AppState {
  const AppState({
    this.setupCompleted = true,
    this.isAuthenticated = true,
  });

  final bool setupCompleted;
  final bool isAuthenticated;
}

final appStateProvider = Provider<AppState>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  ref.watch(featureFlagsStreamProvider);
  final isSetup = repo.getBool(SettingsKeys.setupCompleted);
  return AppState(
    setupCompleted: isSetup,
    isAuthenticated: true,
  );
});

final routerProvider = Provider<GoRouter>((ref) {
  final appState = ref.watch(appStateProvider);

  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      final isSetup = state.matchedLocation == '/setup';
      final isLock = state.matchedLocation == '/lock';

      if (!appState.setupCompleted && !isSetup) {
        return '/setup';
      }
      if (appState.setupCompleted && !appState.isAuthenticated && !isLock) {
        return '/lock';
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
        builder: (context, state) => Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.lock_rounded,
                      size: 64, color: Color(0xFF0F766E)),
                  const SizedBox(height: 16),
                  const Text(
                    'شاشة القفل',
                    style:
                        TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text('أدخل الرقم السري للمتابعة'),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: 200,
                    child: AppButton(
                      text: 'دخول (تجريبي)',
                      onPressed: () => context.go('/'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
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
                builder: (context, state) => const _PlaceholderScreen(
                  title: 'نقطة البيع (Sale)',
                  subtitle: 'امسح الباركود أو اختر المنتج لبدء البيع',
                  icon: Icons.point_of_sale,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/products',
                builder: (context, state) => const _PlaceholderScreen(
                  title: 'المنتجات والمخزون',
                  subtitle: 'إدارة وتعديل الأصناف والأسعار',
                  icon: Icons.inventory_2,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/dashboard',
                builder: (context, state) => const _PlaceholderScreen(
                  title: 'لوحة المتابعة',
                  subtitle: 'مؤشرات الأداء، الأرباح، ومبيعات اليوم',
                  icon: Icons.dashboard,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/more',
                builder: (context, state) => const _PlaceholderScreen(
                  title: 'المزيد',
                  subtitle:
                      'الفواتير، الإعدادات، النسخ الاحتياطي، والمستخدمين',
                  icon: Icons.more_horiz,
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

class _PlaceholderScreen extends StatelessWidget {
  const _PlaceholderScreen({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      title: title,
      description: subtitle,
      icon: icon,
    );
  }
}
