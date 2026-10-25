import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/settings_keys.dart';
import '../settings/settings_providers.dart';
import '../settings/settings_repository.dart';

/// Service providing acoustic and tactile feedback on barcode scans
/// according to docs/04 §8.
class ScanFeedbackService {
  ScanFeedbackService({
    SettingsRepository? settingsRepository,
  }) : _settingsRepo = settingsRepository;

  static const MethodChannel _channel = MethodChannel('com.yomia.pos/feedback');

  final SettingsRepository? _settingsRepo;

  /// Whether sound is enabled in user settings (default true).
  bool get isSoundEnabled =>
      _settingsRepo?.getBool(SettingsKeys.scanSound, defaultValue: true) ?? true;

  /// Emits success feedback (scanner beep tone + tactile vibration motor).
  /// Fire-and-forget so UI updates immediately without microtask delay.
  Future<void> playSuccess() async {
    try {
      unawaited(_channel.invokeMethod<void>('playSuccess').catchError((_) => null));
    } catch (_) {}

    try {
      unawaited(HapticFeedback.vibrate());
      if (isSoundEnabled) {
        unawaited(SystemSound.play(SystemSoundType.click));
      }
    } catch (_) {}
  }

  /// Emits error feedback (error buzz tone + double vibration pulse) when barcode is unknown or rejected.
  /// Fire-and-forget so UI updates immediately without microtask delay.
  Future<void> playError() async {
    try {
      unawaited(_channel.invokeMethod<void>('playError').catchError((_) => null));
    } catch (_) {}

    try {
      unawaited(HapticFeedback.heavyImpact());
      unawaited(
        Future.delayed(const Duration(milliseconds: 100), () {
          try {
            HapticFeedback.heavyImpact();
          } catch (_) {}
        }),
      );
      if (isSoundEnabled) {
        unawaited(SystemSound.play(SystemSoundType.alert));
      }
    } catch (_) {}
  }
}

final scanFeedbackProvider = Provider<ScanFeedbackService>((ref) {
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  return ScanFeedbackService(settingsRepository: settingsRepo);
});
