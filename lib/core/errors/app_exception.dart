abstract class AppException implements Exception {
  const AppException({
    required this.key,
    required this.message,
    this.code,
    this.details,
  });

  final String key;
  final String message;
  final String? code;
  final Map<String, dynamic>? details;

  @override
  String toString() => '$runtimeType(key: $key, message: $message)';
}

class ValidationException extends AppException {
  const ValidationException({
    required this.field,
    required super.key,
    required super.message,
    super.details,
  }) : super(code: 'VALIDATION_ERROR');

  final String field;

  @override
  String toString() => 'ValidationException(field: $field, key: $key, message: $message)';
}

class BusinessRuleException extends AppException {
  const BusinessRuleException({
    required super.key,
    required super.message,
    super.code = 'BUSINESS_RULE_ERROR',
    super.details,
  });
}

class NotFoundException extends AppException {
  const NotFoundException({
    required this.entity,
    required super.message,
    super.key = 'not_found',
    super.details,
  }) : super(code: 'NOT_FOUND');

  final String entity;

  @override
  String toString() => 'NotFoundException(entity: $entity, key: $key, message: $message)';
}

class PermissionDeniedException extends AppException {
  const PermissionDeniedException({
    required this.permission,
    required super.message,
    super.key = 'permission_denied',
    super.details,
  }) : super(code: 'PERMISSION_DENIED');

  final String permission;

  @override
  String toString() => 'PermissionDeniedException(permission: $permission, key: $key)';
}

class LockoutException extends AppException {
  const LockoutException({
    required this.remainingSeconds,
    required super.message,
    super.key = 'account_locked',
    super.details,
  }) : super(code: 'ACCOUNT_LOCKED');

  final int remainingSeconds;

  @override
  String toString() => 'LockoutException(remainingSeconds: $remainingSeconds, key: $key)';
}

class DataIntegrityException extends AppException {
  const DataIntegrityException({
    required super.message,
    super.key = 'data_integrity_error',
    super.details,
  }) : super(code: 'DATA_INTEGRITY_ERROR');
}
