import 'package:dio/dio.dart';

/// Typed error hierarchy returned by the networking layer so ViewModels can
/// handle auth expiry (401), forbidden (403), validation (4xx), server (5xx),
/// and transient offline/network failures (0) distinctly.
enum ApiErrorKind {
  network,
  unauthorized,
  forbidden,
  notFound,
  validation,
  server,
  unknown,
}

final class ApiException implements Exception {
  const ApiException({
    required this.kind,
    required this.message,
    this.statusCode = 0,
  });

  final ApiErrorKind kind;
  final String message;

  /// HTTP status code, or `0` for transient connectivity / timeout errors.
  final int statusCode;

  /// True for transient failures where the user's session MUST remain intact
  /// and cached data may be displayed safely.
  bool get isTransient => kind == ApiErrorKind.network || kind == ApiErrorKind.server;

  factory ApiException.fromDioException(DioException error) {
    final response = error.response;
    final statusCode = response?.statusCode ?? 0;

    if (statusCode == 0 ||
        error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return const ApiException(
        kind: ApiErrorKind.network,
        message: 'Sin conexión con el servidor. Verifica tu señal e inténtalo de nuevo.',
        statusCode: 0,
      );
    }

    final serverMessage = _extractServerMessage(response?.data);

    if (statusCode == 401) {
      return ApiException(
        kind: ApiErrorKind.unauthorized,
        message: serverMessage ?? 'Tu sesión expiró. Inicia sesión nuevamente.',
        statusCode: statusCode,
      );
    }

    if (statusCode == 403) {
      return ApiException(
        kind: ApiErrorKind.forbidden,
        message: serverMessage ?? 'No tienes permiso para realizar esta acción.',
        statusCode: statusCode,
      );
    }

    if (statusCode == 404) {
      return ApiException(
        kind: ApiErrorKind.notFound,
        message: serverMessage ?? 'No se encontró el recurso solicitado.',
        statusCode: statusCode,
      );
    }

    if (statusCode >= 400 && statusCode < 500) {
      return ApiException(
        kind: ApiErrorKind.validation,
        message: serverMessage ?? 'Revisa los datos enviados e inténtalo de nuevo.',
        statusCode: statusCode,
      );
    }

    if (statusCode >= 500) {
      return ApiException(
        kind: ApiErrorKind.server,
        message: serverMessage ?? 'El servidor tuvo un problema temporal. Intenta más tarde.',
        statusCode: statusCode,
      );
    }

    return ApiException(
      kind: ApiErrorKind.unknown,
      message: serverMessage ?? 'Ocurrió un error inesperado.',
      statusCode: statusCode,
    );
  }

  static String? _extractServerMessage(Object? data) {
    if (data is Map<String, Object?>) {
      final msg = data['message'];
      if (msg is String && msg.trim().isNotEmpty) {
        return msg.trim();
      }
      if (msg is List<Object?>) {
        final lines = msg.whereType<String>().where((s) => s.trim().isNotEmpty).toList();
        if (lines.isNotEmpty) {
          return lines.join('\n');
        }
      }
    }
    return null;
  }

  @override
  String toString() => 'ApiException($kind, status=$statusCode): $message';
}
