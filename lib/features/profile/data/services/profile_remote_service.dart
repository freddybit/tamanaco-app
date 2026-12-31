import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/json_parsers.dart';
import '../../domain/models/player_profile.dart';
import '../dtos/profile_dtos.dart';

/// HTTP service wrapping self-service `/players/me`, `/storage/presign-upload`,
/// `/place`, and `/clubs` endpoints.
class ProfileRemoteService {
  ProfileRemoteService({
    required this._dio,
    Dio? rawUploadDio,
  }) : _rawUploadDio = rawUploadDio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 20),
                receiveTimeout: const Duration(seconds: 30),
                sendTimeout: const Duration(seconds: 60),
              ),
            );

  static const int maxUploadBytes = 2097152; // 2 MB

  final Dio _dio;
  final Dio _rawUploadDio;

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
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        kind: ApiErrorKind.unknown,
        message: 'No se pudo procesar tu ficha de jugador.',
      );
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
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        kind: ApiErrorKind.unknown,
        message: 'No se pudo procesar tu historial de partidos.',
      );
    }
  }

  Future<List<PlayerPlaceOption>> getPlaces() async {
    try {
      final response = await _dio.get<List<Object?>>('/place');
      return jsonMapList(response.data)
          .map(PlayerPlaceOption.fromJson)
          .where((p) => p.placeKey > 0)
          .toList(growable: false);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<List<PlayerClubOption>> getClubs() async {
    try {
      final response = await _dio.get<List<Object?>>('/clubs');
      return jsonMapList(response.data)
          .map(PlayerClubOption.fromJson)
          .where((c) => c.clubKey > 0)
          .toList(growable: false);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<PresignUploadResponseDto> presignPlayerPhotoUpload({
    required int fileSize,
  }) async {
    if (fileSize < 1 || fileSize > maxUploadBytes) {
      throw const ApiException(
        kind: ApiErrorKind.validation,
        message: 'El tamaño de la imagen debe estar entre 1 byte y 2 MB.',
      );
    }
    try {
      final response = await _dio.post<Map<String, Object?>>(
        '/storage/presign-upload',
        data: PresignUploadRequestDto(fileSize: fileSize).toJson(),
      );
      final data = response.data;
      if (data == null) {
        throw const ApiException(
          kind: ApiErrorKind.unknown,
          message: 'No se recibió la URL de subida.',
        );
      }
      final presign = PresignUploadResponseDto.fromJson(data);
      if (presign.objectKey.trim().isEmpty || presign.uploadUrl.trim().isEmpty) {
        throw const ApiException(
          kind: ApiErrorKind.unknown,
          message: 'La respuesta de subida está incompleta.',
        );
      }
      return presign;
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        kind: ApiErrorKind.unknown,
        message: 'No se pudo preparar la subida de la imagen.',
      );
    }
  }

  /// Uploads raw WebP bytes directly to a presigned storage URL using a clean
  /// [Dio] client without any JWT `Authorization` header.
  Future<void> uploadBytesToPresignedUrl({
    required String uploadUrl,
    required Uint8List bytes,
    String contentType = 'image/webp',
    void Function(double progress)? onProgress,
  }) async {
    try {
      await _rawUploadDio.put<String>(
        uploadUrl,
        data: Stream<List<int>>.fromIterable(<List<int>>[bytes]),
        options: Options(
          contentType: contentType,
          headers: <String, Object>{
            Headers.contentLengthHeader: bytes.length,
          },
          responseType: ResponseType.plain,
        ),
        onSendProgress: (sent, total) {
          final denominator = total > 0 ? total : bytes.length;
          if (denominator > 0) {
            onProgress?.call((sent / denominator).clamp(0.0, 1.0));
          }
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    } catch (_) {
      throw const ApiException(
        kind: ApiErrorKind.unknown,
        message: 'No se pudo subir la imagen al servidor de almacenamiento.',
      );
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
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        kind: ApiErrorKind.unknown,
        message: 'No se pudo procesar la respuesta del perfil.',
      );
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
