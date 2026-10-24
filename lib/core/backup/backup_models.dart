import 'dart:io';
import 'package:flutter/foundation.dart';
import '../errors/app_exception.dart';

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

class NewerSchemaException extends AppException {
  const NewerSchemaException(String message)
      : super(
          key: 'newer_schema',
          message: message,
          code: 'NEWER_SCHEMA',
        );
}

class CorruptedBackupException extends AppException {
  const CorruptedBackupException(String message)
      : super(
          key: 'corrupted_backup',
          message: message,
          code: 'CORRUPTED_BACKUP',
        );
}

class InvalidBackupFileException extends AppException {
  const InvalidBackupFileException(String message)
      : super(
          key: 'invalid_backup_file',
          message: message,
          code: 'INVALID_BACKUP_FILE',
        );
}

class BackupConfirmationException extends AppException {
  const BackupConfirmationException([String message = 'يجب كتابة كلمة استرجاع للتأكيد'])
      : super(
          key: 'invalid_confirmation_word',
          message: message,
          code: 'BACKUP_CONFIRMATION_INVALID',
        );
}

class BackupDestinationException extends AppException {
  const BackupDestinationException([String message = 'مسار قاعدة البيانات النشطة غير محدد للاسترجاع'])
      : super(
          key: 'destination_db_missing',
          message: message,
          code: 'BACKUP_DESTINATION_MISSING',
        );
}
