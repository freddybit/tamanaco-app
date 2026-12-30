import 'package:dio/dio.dart';

import '../../../../core/network/api_exception.dart';
import '../../../profile/domain/models/player_profile.dart';
import '../../domain/models/directory_player.dart';

/// Read-only HTTP service for `/players/directory*` endpoints.
class DirectoryRemoteService {
  const DirectoryRemoteService({required this._dio});

  final Dio _dio;

  Future<List<DirectoryPlayer>> listDirectory({
    String? search,
    String? sex,
  }) async {
    try {
      final query = <String, Object?>{
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        if (sex != null && (sex == 'M' || sex == 'F')) 'sex': sex,
      };
      final response = await _dio.get<List<Object?>>(
        '/players/directory',
        queryParameters: query.isEmpty ? null : query,
      );
      final raw = response.data ?? const <Object?>[];
      return raw
          .whereType<Map<String, Object?>>()
          .map(DirectoryPlayer.fromJson)
          .toList(growable: false);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<DirectoryPlayer> getDirectoryProfile(int profileKey) async {
    try {
      final response =
          await _dio.get<Map<String, Object?>>('/players/directory/$profileKey');
      final data = response.data;
      if (data == null) {
        throw const ApiException(
          kind: ApiErrorKind.notFound,
          message: 'No se encontró el jugador solicitado.',
          statusCode: 404,
        );
      }
      return DirectoryPlayer.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<PlayerMatchHistory> getDirectoryMatches(int profileKey) async {
    try {
      final response = await _dio
          .get<Map<String, Object?>>('/players/directory/$profileKey/matches');
      final data = response.data;
      if (data == null) {
        throw const ApiException(
          kind: ApiErrorKind.unknown,
          message: 'No se pudo cargar el historial del jugador.',
        );
      }
      return PlayerMatchHistory.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}
