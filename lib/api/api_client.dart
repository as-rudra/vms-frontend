import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'api_exception.dart';

/// Reusable HTTP JSON client that centralizes base URL resolution, headers,
/// timeouts, response decoding, and backend `ApiErrorResponse` handling.
class ApiClient {
  ApiClient({
    required this.config,
    http.Client? httpClient,
  })  : _httpClient = httpClient ?? http.Client(),
        _ownsClient = httpClient == null;

  final ApiConfig config;
  final http.Client _httpClient;
  final bool _ownsClient;

  static const Map<String, String> _baseHeaders = {
    'Accept': 'application/json',
  };

  static const Map<String, String> _jsonHeaders = {
    'Accept': 'application/json',
    'Content-Type': 'application/json; charset=utf-8',
  };

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, String>? queryParameters,
  }) async {
    final uri = config.buildUri(path, queryParameters);
    final response = await _send(
      () => _httpClient.get(uri, headers: _baseHeaders),
    );
    return _decodeJsonObject(response);
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    required Map<String, dynamic> body,
  }) async {
    final uri = config.buildUri(path);
    final response = await _send(
      () => _httpClient.post(
        uri,
        headers: _jsonHeaders,
        body: jsonEncode(body),
      ),
    );
    return _decodeJsonObject(response);
  }

  Future<Map<String, dynamic>> putJson(
    String path, {
    required Map<String, dynamic> body,
  }) async {
    final uri = config.buildUri(path);
    final response = await _send(
      () => _httpClient.put(
        uri,
        headers: _jsonHeaders,
        body: jsonEncode(body),
      ),
    );
    return _decodeJsonObject(response);
  }

  Future<void> delete(String path) async {
    final uri = config.buildUri(path);
    final response = await _send(
      () => _httpClient.delete(uri, headers: _baseHeaders),
    );
    _ensureSuccess(response);
  }

  Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      return await request().timeout(config.requestTimeout);
    } on TimeoutException {
      throw const ApiException(
        message:
            'The server took too long to respond. Please check that the backend is running and try again.',
        isNetworkError: true,
      );
    } on http.ClientException {
      throw ApiException(
        message:
            'Unable to connect to the VMS server (${config.baseUrl.isEmpty ? 'current origin' : config.baseUrl}). '
            'Please check that the backend is running and try again.',
        isNetworkError: true,
      );
    } catch (error) {
      if (error is ApiException) rethrow;
      throw const ApiException(
        message: 'A network error occurred while communicating with the server. Please try again.',
        isNetworkError: true,
      );
    }
  }

  Map<String, dynamic> _decodeJsonObject(http.Response response) {
    _ensureSuccess(response);

    if (response.body.trim().isEmpty) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'The server returned an empty response body.',
      );
    }

    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Unexpected response format received from server.',
      );
    } on FormatException {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Failed to parse JSON response from server.',
      );
    }
  }

  void _ensureSuccess(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }

    final bodyText = utf8.decode(response.bodyBytes, allowMalformed: true).trim();
    if (bodyText.isNotEmpty) {
      try {
        final decoded = jsonDecode(bodyText);
        if (decoded is Map<String, dynamic>) {
          throw ApiException.fromJson(decoded, statusCode: response.statusCode);
        }
      } on FormatException {
        // Fall through to generic status-based message below.
      }
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _defaultMessageForStatus(response.statusCode),
    );
  }

  String _defaultMessageForStatus(int statusCode) {
    return switch (statusCode) {
      400 => 'Invalid request data. Please check your input and try again.',
      401 => 'Authentication is required to perform this action.',
      403 => 'You do not have permission to perform this action.',
      404 => 'The requested vehicle record could not be found.',
      409 => 'A vehicle with this vehicle number already exists.',
      500 => 'An internal server error occurred. Please try again later.',
      503 => 'The backend service is temporarily unavailable.',
      _ => 'Request failed with HTTP status $statusCode.',
    };
  }

  void dispose() {
    if (_ownsClient) {
      _httpClient.close();
    }
  }
}

