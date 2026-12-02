/// Represents a single field validation error returned by the backend
/// (`vms_backend.vms_backend.exception.FieldValidationError`).
class FieldValidationError {
  const FieldValidationError({
    required this.field,
    required this.message,
  });

  factory FieldValidationError.fromJson(Map<String, dynamic> json) {
    return FieldValidationError(
      field: (json['field'] as String?) ?? '',
      message: (json['message'] as String?) ?? 'Invalid value',
    );
  }

  final String field;
  final String message;
}

/// Typed exception representing HTTP, validation, network, or parsing failures
/// returned by the API layer (`ApiErrorResponse` contract).
class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.error,
    this.path,
    this.timestamp,
    this.fieldErrors = const [],
    this.isNetworkError = false,
  });

  factory ApiException.fromJson(
    Map<String, dynamic> json, {
    required int statusCode,
  }) {
    final rawFieldErrors = json['fieldErrors'];
    final parsedFieldErrors = rawFieldErrors is List
        ? rawFieldErrors
            .whereType<Map<String, dynamic>>()
            .map(FieldValidationError.fromJson)
            .toList()
        : const <FieldValidationError>[];

    final rawTimestamp = json['timestamp'] as String?;

    return ApiException(
      statusCode: (json['status'] as num?)?.toInt() ?? statusCode,
      error: json['error'] as String?,
      message: (json['message'] as String?) ?? 'Request failed ($statusCode)',
      path: json['path'] as String?,
      timestamp: rawTimestamp != null ? DateTime.tryParse(rawTimestamp) : null,
      fieldErrors: parsedFieldErrors,
    );
  }

  final String message;
  final int? statusCode;
  final String? error;
  final String? path;
  final DateTime? timestamp;
  final List<FieldValidationError> fieldErrors;
  final bool isNetworkError;

  bool get isConflict => statusCode == 409;
  bool get isNotFound => statusCode == 404;
  bool get isValidationError => statusCode == 400 && fieldErrors.isNotEmpty;

  /// Returns a field-name -> message map for displaying inline form errors.
  Map<String, String> get fieldErrorMap {
    final map = <String, String>{};
    for (final item in fieldErrors) {
      if (item.field.isNotEmpty && !map.containsKey(item.field)) {
        map[item.field] = item.message;
      }
    }
    return map;
  }

  @override
  String toString() => 'ApiException(statusCode: $statusCode, message: $message)';
}

