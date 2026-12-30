import 'package:dio/dio.dart';

import '../../../../core/network/api_exception.dart';
import '../../domain/models/auth_user.dart';
import '../dtos/auth_dtos.dart';

/// Thin HTTP service for `/auth/*` endpoints.
class AuthRemoteService {
  const AuthRemoteService({required this._dio});

  final Dio _dio;

  Future<LoginResponseDto> login(LoginRequestDto request) async {
    try {
      final response = await _dio.post<Map<String, Object?>>(
        '/auth/login',
        data: request.toJson(),
      );
      return LoginResponseDto.fromJson(response.data ?? const <String, Object?>{});
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    } on FormatException catch (e) {
      throw ApiException(kind: ApiErrorKind.unknown, message: e.message);
    }
  }

  Future<AuthUser> getMe() async {
    try {
      final response = await _dio.get<Map<String, Object?>>('/auth/me');
      final data = response.data;
      if (data == null) {
        throw const ApiException(
          kind: ApiErrorKind.unknown,
          message: 'No se recibieron datos de sesión.',
        );
      }
      return AuthUser.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<LoginResponseDto> updateMyEmail(UpdateMyEmailRequestDto request) async {
    try {
      final response = await _dio.patch<Map<String, Object?>>(
        '/auth/me/email',
        data: request.toJson(),
      );
      return LoginResponseDto.fromJson(response.data ?? const <String, Object?>{});
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    } on FormatException catch (e) {
      throw ApiException(kind: ApiErrorKind.unknown, message: e.message);
    }
  }

  Future<void> updateMyPassword(UpdateMyPasswordRequestDto request) async {
    try {
      await _dio.patch<Map<String, Object?>>(
        '/auth/me/password',
        data: request.toJson(),
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}
