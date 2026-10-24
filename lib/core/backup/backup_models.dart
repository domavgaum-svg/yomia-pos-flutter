import 'dart:io';
import 'package:flutter/foundation.dart';

@immutable
class BackupFileInfo {
  const BackupFileInfo({
    required this.file,
    required this.fileName,
    required this.sizeBytes,
    required this.createdAt,
    required this.isAuto,
  });

  final File file;
  final String fileName;
  final int sizeBytes;
  final DateTime createdAt;
  final bool isAuto;

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}

@immutable
class BackupValidationSummary {
  const BackupValidationSummary({
    required this.businessName,
    required this.productsCount,
    required this.invoicesCount,
    this.lastInvoiceDate,
    required this.schemaVersion,
    required this.isValid,
    this.errorMessage,
  });

  final String businessName;
  final int productsCount;
  final int invoicesCount;
  final DateTime? lastInvoiceDate;
  final int schemaVersion;
  final bool isValid;
  final String? errorMessage;
}

class NewerSchemaException implements Exception {
  NewerSchemaException(this.message);
  final String message;
  @override
  String toString() => message;
}

class CorruptedBackupException implements Exception {
  CorruptedBackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

class InvalidBackupFileException implements Exception {
  InvalidBackupFileException(this.message);
  final String message;
  @override
  String toString() => message;
}
