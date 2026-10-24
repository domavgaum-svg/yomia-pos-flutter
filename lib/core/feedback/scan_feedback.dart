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

  final SettingsRepository? _settingsRepo;

  /// Whether sound is enabled in user settings (default true).
  bool get isSoundEnabled =>
      _settingsRepo?.getBool(SettingsKeys.scanSound, defaultValue: true) ?? true;

  /// Emits success feedback (short click/beep + tactile haptic).
  Future<void> playSuccess() async {
    try {
      unawaited(HapticFeedback.mediumImpact());

      if (isSoundEnabled) {
        unawaited(SystemSound.play(SystemSoundType.click));
      }
    } catch (_) {
      // Ignore MissingPluginException in headless test environments
    }
  }

  /// Emits error feedback (distinct buzz haptic + alert sound) when barcode is unknown or rejected.
  Future<void> playError() async {
    try {
      // Two rapid heavy pulses mimic an error buzz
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
    } catch (_) {
      // Ignore MissingPluginException in headless test environments
    }
  }
}

final scanFeedbackProvider = Provider<ScanFeedbackService>((ref) {
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  return ScanFeedbackService(settingsRepository: settingsRepo);
});
