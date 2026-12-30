import 'package:dio/dio.dart';

import '../config/env.dart';
import '../storage/secure_token_store.dart';

/// Configured HTTP client with JWT attachment and strict 401/403 vs transient
/// error handling.
///
/// - `401`: triggers [onUnauthorized] so the session is cleared and routed to login.
/// - `403`: does NOT clear the session; surfaced as forbidden error in UI.
/// - `0` / `5xx`: does NOT clear the session; preserves cached data / retry flow.
final class DioClient {
  DioClient({
    required this._tokenStore,
    this._onUnauthorized,
    String? baseUrl,
  }) : dio = Dio(
          BaseOptions(
            baseUrl: baseUrl ?? Env.normalizedApiBaseUrl,
            connectTimeout: const Duration(seconds: 12),
            receiveTimeout: const Duration(seconds: 15),
            sendTimeout: const Duration(seconds: 15),
            headers: const <String, String>{
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
          ),
        ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _tokenStore.readToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          if (error.response?.statusCode == 401) {
            await _tokenStore.clearToken();
            _onUnauthorized?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  final Dio dio;
  final TokenStore _tokenStore;
  final void Function()? _onUnauthorized;
}
