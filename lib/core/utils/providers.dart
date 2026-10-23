import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../logging/app_logger.dart';
import 'clock.dart';
import 'uuid_generator.dart';

final clockProvider = Provider<Clock>((ref) {
  return const SystemClock();
});

final loggerProvider = Provider<AppLogger>((ref) {
  return const AppLogger('App');
});

final uuidProvider = Provider<UuidGenerator>((ref) {
  return const UuidGenerator();
});
