import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../db/app_database.dart';
import '../services/counter_service.dart';
import '../utils/providers.dart';
import 'feature_flags.dart';
import 'mode_presets.dart';
import 'settings_repository.dart';

/// Central database provider. Can be overridden in tests.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// SettingsRepository provider.
final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final clock = ref.watch(clockProvider);
  final repo = SettingsRepository(db: db, clock: clock);
  if (!repo.isInitialized) {
    repo.init();
  }
  ref.onDispose(repo.dispose);
  return repo;
});

/// Feature flags stream provider.
final featureFlagsStreamProvider = StreamProvider<FeatureFlags>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  return repo.watchFeatureFlags();
});

/// Settings stream provider that emits whenever any setting changes.
final settingsStreamProvider = StreamProvider<Map<String, String>>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  return repo.watchAll();
});

/// Current feature flags provider.
/// Defaults to retail preset until repository is initialized.
final currentFeatureFlagsProvider = Provider<FeatureFlags>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  final asyncFlags = ref.watch(featureFlagsStreamProvider);
  return asyncFlags.value ??
      (repo.isInitialized
          ? repo.getFeatureFlags()
          : FeatureFlags.fromMap(ModePresets.retailPreset));
});

/// CounterService provider.
final counterServiceProvider = Provider<CounterService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return CounterService(db);
});
