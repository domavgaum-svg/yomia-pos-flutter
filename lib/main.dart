import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/db/app_database.dart';
import 'core/logging/app_logger.dart';
import 'core/settings/settings_providers.dart';
import 'core/settings/settings_repository.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppLogger.setupGlobalErrorLogging();

  final db = AppDatabase();
  final settingsRepo = SettingsRepository(db: db);
  await settingsRepo.init();

  runApp(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
      ],
      child: const KashirApp(),
    ),
  );
}
