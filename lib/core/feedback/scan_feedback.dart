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

  /// Emits success feedback (short click/beep + light haptic).
  Future<void> playSuccess() async {
    unawaited(HapticFeedback.lightImpact());

    if (isSoundEnabled) {
      unawaited(SystemSound.play(SystemSoundType.click));
    }
  }

  /// Emits error feedback (distinct buzz haptic + alert sound) when barcode is unknown or rejected.
  Future<void> playError() async {
    // Two rapid heavy pulses mimic an error buzz
    unawaited(HapticFeedback.heavyImpact());
    unawaited(
      Future.delayed(const Duration(milliseconds: 100), () {
        HapticFeedback.heavyImpact();
      }),
    );

    if (isSoundEnabled) {
      unawaited(SystemSound.play(SystemSoundType.alert));
    }
  }
}

final scanFeedbackProvider = Provider<ScanFeedbackService>((ref) {
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  return ScanFeedbackService(settingsRepository: settingsRepo);
});
