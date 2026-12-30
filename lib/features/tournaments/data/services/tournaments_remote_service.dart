import 'package:dio/dio.dart';

import '../../../../core/network/api_exception.dart';
import '../../domain/models/portal_tournament.dart';

/// Read-only HTTP service for `/tournaments/portal/*` list and detail routes.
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
    }
  }
}
