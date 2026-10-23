import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';

enum LogLevel { debug, info, warning, error }

class AppLogger {
  const AppLogger([this._name = 'Kashir']);

  final String _name;

  void d(String message) {
    if (kDebugMode) {
      developer.log(
        message,
        name: _name,
        level: 500, // Level.FINE
      );
    }
  }

  void i(String message) {
    developer.log(
      message,
      name: _name,
      level: 800, // Level.INFO
    );
  }

  void w(String message, [Object? error, StackTrace? stackTrace]) {
    developer.log(
      message,
      name: _name,
      level: 900, // Level.WARNING
      error: error,
      stackTrace: stackTrace,
    );
  }

  void e(String message, [Object? error, StackTrace? stackTrace]) {
    developer.log(
      message,
      name: _name,
      level: 1000, // Level.SEVERE
      error: error,
      stackTrace: stackTrace,
    );
  }

  static void setupGlobalErrorLogging() {
    FlutterError.onError = (details) {
      developer.log(
        'FlutterError: ${details.exceptionAsString()}',
        name: 'FlutterError',
        level: 1000,
        error: details.exception,
        stackTrace: details.stack,
      );
    };

    PlatformDispatcher.instance.onError = (error, stack) {
      developer.log(
        'PlatformDispatcher error: $error',
        name: 'PlatformDispatcher',
        level: 1000,
        error: error,
        stackTrace: stack,
      );
      return true;
    };
  }
}
