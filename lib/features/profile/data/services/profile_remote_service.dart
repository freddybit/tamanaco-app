import 'package:dio/dio.dart';

import '../../../../core/network/api_exception.dart';
import '../../domain/models/player_profile.dart';
import '../dtos/profile_dtos.dart';

/// HTTP service wrapping self-service `/players/me` endpoints.
class ProfileRemoteService {
  const ProfileRemoteService({required this._dio});

  final Dio _dio;

  Future<PlayerProfile> getMyProfile() async {
    try {
      final response = await _dio.get<Map<String, Object?>>('/players/me');
      final data = response.data;
      if (data == null) {
        throw const ApiException(
          kind: ApiErrorKind.unknown,
          message: 'No se recibió la ficha del jugador.',
        );
      }
      return PlayerProfile.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<PlayerMatchHistory> getMyMatchHistory() async {
    try {
      final response = await _dio.get<Map<String, Object?>>('/players/me/matches');
      final data = response.data;
      if (data == null) {
        throw const ApiException(
          kind: ApiErrorKind.unknown,
          message: 'No se recibió el historial de partidos.',
        );
      }
      return PlayerMatchHistory.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<PlayerProfile> updateMyProfile(UpdateMyProfileRequestDto request) async {
    try {
      final response = await _dio.patch<Map<String, Object?>>(
        '/players/me',
        data: request.toJson(),
      );
      final data = response.data;
      if (data == null) {
        throw const ApiException(
          kind: ApiErrorKind.unknown,
          message: 'No se recibió el perfil actualizado.',
        );
      }
      return PlayerProfile.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> deactivateMyProfile(DeactivateMyProfileRequestDto request) async {
    try {
      await _dio.delete<Map<String, Object?>>(
        '/players/me',
        data: request.toJson(),
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}
