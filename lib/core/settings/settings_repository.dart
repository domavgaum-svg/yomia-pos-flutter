import 'dart:async';
import 'package:drift/drift.dart';
import '../db/app_database.dart';
import '../utils/clock.dart';
import 'feature_flags.dart';
import 'mode_presets.dart';
import 'settings_keys.dart';

class SettingsRepository {
  SettingsRepository({
    required this.db,
    Clock? clock,
  }) : _clock = clock ?? const SystemClock();

  final AppDatabase db;
  final Clock _clock;
  final Map<String, String> _cache = {};
  final StreamController<Map<String, String>> _controller =
      StreamController<Map<String, String>>.broadcast();

  bool _initialized = false;
  bool get isInitialized => _initialized;

  /// Loads settings from database into memory cache.
  Future<void> init() async {
    final rows = await db.select(db.settings).get();
    _cache.clear();
    for (final row in rows) {
      _cache[row.key] = row.value;
    }
    _initialized = true;
    _controller.add(Map.unmodifiable(_cache));
  }

  String getString(String key, {String defaultValue = ''}) {
    return _cache[key] ?? defaultValue;
  }

  int getInt(String key, {int defaultValue = 0}) {
    final val = _cache[key];
    if (val == null) return defaultValue;
    return int.tryParse(val.trim()) ?? defaultValue;
  }

  bool getBool(String key, {bool defaultValue = false}) {
    final val = _cache[key];
    if (val == null) return defaultValue;
    final clean = val.trim().toLowerCase();
    return clean == '1' || clean == 'true' || clean == 'on' || clean == 'yes';
  }

  /// Whether the database schema is officially frozen (v1 / Pilot 1).
  /// Once frozen, structural schema changes must happen exclusively via Drift migrations.
  bool get isSchemaFrozen => getBool(SettingsKeys.schemaFrozen, defaultValue: true);

  Future<void> setString(String key, String value) async {
    final now = _clock.now().toUtc();
    await db.into(db.settings).insertOnConflictUpdate(
          SettingsCompanion(
            key: Value(key),
            value: Value(value),
            updatedAt: Value(now),
          ),
        );
    _cache[key] = value;
    _controller.add(Map.unmodifiable(_cache));
  }

  Future<void> setInt(String key, int value) => setString(key, value.toString());

  Future<void> setBool(String key, bool value) =>
      setString(key, value ? '1' : '0');

  Future<void> setAll(Map<String, String> entries) async {
    final now = _clock.now().toUtc();
    await db.transaction(() async {
      for (final entry in entries.entries) {
        await db.into(db.settings).insertOnConflictUpdate(
              SettingsCompanion(
                key: Value(entry.key),
                value: Value(entry.value),
                updatedAt: Value(now),
              ),
            );
      }
    });
    _cache.addAll(entries);
    _controller.add(Map.unmodifiable(_cache));
  }

  Future<void> applyPreset(AppMode mode) async {
    final preset = ModePresets.getPreset(mode);
    await setAll(preset);
  }

  FeatureFlags getFeatureFlags() {
    return FeatureFlags.fromMap(_cache);
  }

  Stream<FeatureFlags> watchFeatureFlags() async* {
    yield getFeatureFlags();
    yield* _controller.stream.map(FeatureFlags.fromMap);
  }

  Stream<Map<String, String>> watchAll() async* {
    yield Map.unmodifiable(_cache);
    yield* _controller.stream;
  }

  Stream<String?> watch(String key) async* {
    yield _cache[key];
    yield* _controller.stream.map((m) => m[key]).distinct();
  }

  void dispose() {
    _controller.close();
  }
}
