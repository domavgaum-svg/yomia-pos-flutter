import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/theme/brand_tokens.dart';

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

    // Custom ErrorWidget.builder active in release too to prevent blank/frozen screens
    ErrorWidget.builder = (FlutterErrorDetails details) {
      return Material(
        color: BrandColors.surface,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Builder(
              builder: (ctx) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline,
                    color: BrandColors.error,
                    size: 48,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'عذراً، حدث خطأ غير متوقع في هذه الشاشة',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: BrandColors.ink,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    kDebugMode
                        ? details.exceptionAsString()
                        : 'يمكنك الرجوع للمتابعة بأمان دون فقد بياناتك',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      color: BrandColors.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: () {
                      final nav = Navigator.maybeOf(ctx);
                      if (nav != null && nav.canPop()) {
                        nav.pop();
                      }
                    },
                    icon: const Icon(Icons.arrow_back, size: 18),
                    label: const Text(
                      'رجوع',
                      style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: BrandColors.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    };
  }
}
