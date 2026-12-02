import 'package:flutter/foundation.dart';

/// Environment-aware API configuration for development and production builds.
///
/// Configure at build/run time using `--dart-define`:
/// - Development (default): `flutter run -d chrome` -> `http://localhost:8080`
/// - Custom dev URL: `flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8081`
/// - Production: `flutter build web --dart-define=APP_ENV=prod --dart-define=API_BASE_URL=https://api.example.com`
///
/// If `APP_ENV=prod` is set without `API_BASE_URL`, requests default to the
/// current web origin (ideal when frontend and API share a reverse proxy).
class ApiConfig {
  const ApiConfig({
    required this.environment,
    required this.baseUrl,
    this.requestTimeout = const Duration(seconds: 15),
  });

  factory ApiConfig.fromEnvironment() {
    const rawEnv = String.fromEnvironment('APP_ENV', defaultValue: 'dev');
    const definedBaseUrl = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: '',
    );

    final normalizedEnv = rawEnv.trim().toLowerCase();
    final isProd = normalizedEnv == 'prod' || normalizedEnv == 'production';
    final environment = isProd ? 'production' : 'development';

    final resolvedBaseUrl = _resolveBaseUrl(
      definedBaseUrl: definedBaseUrl,
      isProduction: isProd,
    );

    return ApiConfig(
      environment: environment,
      baseUrl: resolvedBaseUrl,
    );
  }

  static const String defaultDevBaseUrl = 'http://localhost:8080';

  final String environment;
  final String baseUrl;
  final Duration requestTimeout;

  bool get isProduction => environment == 'production';

  String get environmentLabel => isProduction ? 'Production API' : 'Dev API';

  /// Builds a full request [Uri] for an API path such as `/api/v1/vehicles`.
  Uri buildUri(String path, [Map<String, String>? queryParameters]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final rawUri = baseUrl.isEmpty
        ? Uri.parse(normalizedPath)
        : Uri.parse('$baseUrl$normalizedPath');

    if (queryParameters == null || queryParameters.isEmpty) {
      return rawUri;
    }

    return rawUri.replace(queryParameters: queryParameters);
  }

  static String _resolveBaseUrl({
    required String definedBaseUrl,
    required bool isProduction,
  }) {
    final trimmed = definedBaseUrl.trim();
    if (trimmed.isNotEmpty) {
      return _stripTrailingSlash(trimmed);
    }

    if (isProduction) {
      if (kIsWeb &&
          (Uri.base.scheme == 'http' || Uri.base.scheme == 'https')) {
        return _stripTrailingSlash(Uri.base.origin);
      }
      return '';
    }

    return defaultDevBaseUrl;
  }

  static String _stripTrailingSlash(String url) {
    var result = url;
    while (result.endsWith('/')) {
      result = result.substring(0, result.length - 1);
    }
    return result;
  }
}

