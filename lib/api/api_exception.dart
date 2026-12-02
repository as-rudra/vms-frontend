/// Represents a single field validation error returned by the backend
/// (`vms_backend.vms_backend.exception.FieldValidationError`).
class FieldValidationError {
  const FieldValidationError({
    required this.field,
    required this.message,
  });

  factory FieldValidationError.fromJson(Map<String, dynamic> json) {
    final rawField = (json['field'] as String?) ?? '';
    // Normalize bean validation parameter paths (e.g. "create.request.vehicleNumber" -> "vehicleNumber")
    final normalizedField = rawField.contains('.')
        ? rawField.split('.').last
        : rawField;

    return FieldValidationError(
      field: normalizedField,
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
    final resolvedStatus = (json['status'] as num?)?.toInt() ?? statusCode;
    final rawMessage = ((json['message'] as String?) ?? '').trim();
    final rawFieldErrors = json['fieldErrors'];
    final parsedFieldErrors = rawFieldErrors is List
        ? rawFieldErrors
            .whereType<Map<String, dynamic>>()
            .map(FieldValidationError.fromJson)
            .toList()
        : <FieldValidationError>[];

    final friendlyMessage = _toUserFriendlyMessage(
      statusCode: resolvedStatus,
      rawMessage: rawMessage,
      fieldErrors: parsedFieldErrors,
    );

    final rawTimestamp = json['timestamp'] as String?;

    return ApiException(
      statusCode: resolvedStatus,
      error: json['error'] as String?,
      message: friendlyMessage,
      path: json['path'] as String?,
      timestamp: rawTimestamp != null ? DateTime.tryParse(rawTimestamp) : null,
      fieldErrors: List<FieldValidationError>.unmodifiable(parsedFieldErrors),
    );
  }

  static final RegExp _duplicateVehicleNumberRegex = RegExp(
    r"vehicleNumber\s+'([^']+)'",
    caseSensitive: false,
  );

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

  static String _toUserFriendlyMessage({
    required int statusCode,
    required String rawMessage,
    required List<FieldValidationError> fieldErrors,
  }) {
    final lower = rawMessage.toLowerCase();

    if (statusCode == 409) {
      final match = _duplicateVehicleNumberRegex.firstMatch(rawMessage);
      if (match != null || lower.contains('vehiclenumber') || lower.contains('vehicle number')) {
        if (!fieldErrors.any((e) => e.field == 'vehicleNumber')) {
          fieldErrors.add(
            const FieldValidationError(
              field: 'vehicleNumber',
              message: 'This vehicle number is already registered',
            ),
          );
        }
        final number = match?.group(1);
        if (number != null && number.isNotEmpty) {
          return "Vehicle number '$number' is already registered. Please enter a different vehicle number.";
        }
        return 'A vehicle with this vehicle number is already registered. Please enter a different vehicle number.';
      }

      if (lower.contains('uniqueness') || lower.contains('integrity constraint')) {
        return 'This vehicle conflicts with an existing record. Please check the vehicle number and try again.';
      }
      return rawMessage.isNotEmpty
          ? rawMessage
          : 'A conflict occurred while saving this vehicle.';
    }

    if (statusCode == 400) {
      if (fieldErrors.isNotEmpty) {
        if (rawMessage.isEmpty ||
            lower == 'validation failed for one or more fields' ||
            lower == 'constraint violation') {
          return 'Please review and correct the highlighted fields below.';
        }
        return rawMessage;
      }
      if (lower.contains('malformed json')) {
        return 'Some submitted values are invalid. Please review your entries and try again.';
      }
      return rawMessage.isNotEmpty
          ? rawMessage
          : 'Invalid request data. Please check your input and try again.';
    }

    if (statusCode == 404) {
      if (lower.contains('vehicle')) {
        return 'This vehicle record could not be found. It may have been deleted.';
      }
      return rawMessage.isNotEmpty
          ? rawMessage
          : 'The requested record could not be found.';
    }

    if (statusCode == 422) {
      return rawMessage.isNotEmpty
          ? rawMessage
          : 'This action could not be completed due to a business rule.';
    }

    if (statusCode >= 500) {
      if (rawMessage.isEmpty || lower == 'an unexpected error occurred') {
        return 'A server error occurred while processing your request. Please try again later.';
      }
      return rawMessage;
    }

    return rawMessage.isNotEmpty
        ? rawMessage
        : 'Request failed ($statusCode). Please try again.';
  }

  @override
  String toString() => 'ApiException(statusCode: $statusCode, message: $message)';
}
