import 'package:dio/dio.dart';

import '../../../../core/network/api_exception.dart';
import '../../domain/models/portal_tournament.dart';

/// Read-only HTTP service for `/tournaments/portal/*` list, detail, and stats routes.
class TournamentsRemoteService {
  const TournamentsRemoteService({required this._dio});

  final Dio _dio;

  Future<List<PortalTournamentSummary>> getMyTournaments() async {
    try {
      final response = await _dio.get<List<Object?>>('/tournaments/portal/my');
      final raw = response.data ?? const <Object?>[];
      return raw
          .whereType<Map<String, Object?>>()
          .map(PortalTournamentSummary.fromJson)
          .toList(growable: false);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        kind: ApiErrorKind.unknown,
        message: 'No se pudo procesar la lista de torneos.',
      );
    }
  }

  Future<List<PortalTournamentSummary>> getExploreTournaments() async {
    try {
      final response =
          await _dio.get<List<Object?>>('/tournaments/portal/explore');
      final raw = response.data ?? const <Object?>[];
      return raw
          .whereType<Map<String, Object?>>()
          .map(PortalTournamentSummary.fromJson)
          .toList(growable: false);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        kind: ApiErrorKind.unknown,
        message: 'No se pudo procesar los torneos disponibles.',
      );
    }
  }

  Future<PortalTournamentDetail> getTournamentDetail(int tourKey) async {
    try {
      final response = await _dio
          .get<Map<String, Object?>>('/tournaments/portal/$tourKey');
      final data = response.data;
      if (data == null) {
        throw const ApiException(
          kind: ApiErrorKind.notFound,
          message: 'No se encontró el torneo solicitado.',
          statusCode: 404,
        );
      }
      return PortalTournamentDetail.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        kind: ApiErrorKind.unknown,
        message: 'No se pudo procesar el detalle del torneo.',
      );
    }
  }

  Future<ParticipantTournamentStats> getParticipantStats(
    int tourKey,
    int parKey,
  ) async {
    try {
      final response = await _dio.get<Map<String, Object?>>(
        '/tournaments/portal/$tourKey/participants/$parKey/stats',
      );
      final data = response.data;
      if (data == null) {
        throw const ApiException(
          kind: ApiErrorKind.notFound,
          message: 'No se encontraron estadísticas para esta inscripción.',
          statusCode: 404,
        );
      }
      return ParticipantTournamentStats.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        kind: ApiErrorKind.unknown,
        message: 'No se pudieron procesar las estadísticas del participante.',
      );
    }
  }
}
