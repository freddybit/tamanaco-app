import 'package:dio/dio.dart';

import '../../../../core/network/api_exception.dart';
import '../../domain/models/pending_results.dart';

/// HTTP service wrapping self-service match proposal and pending-results endpoints.
class MatchesRemoteService {
  const MatchesRemoteService({required this._dio});

  final Dio _dio;

  Future<PendingResultsPayload> getPendingResults() async {
    try {
      final response = await _dio
          .get<Map<String, Object?>>('/tournaments/portal/pending-results');
      final data = response.data;
      if (data == null) {
        return const PendingResultsPayload.empty();
      }
      return PendingResultsPayload.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> submitProposal({
    required int tourKey,
    required int matchKey,
    required String status,
    int? winnerSlot,
    List<SetScoreInput>? sets,
  }) async {
    try {
      await _dio.post<Map<String, Object?>>(
        '/tournaments/portal/$tourKey/matches/$matchKey/proposal',
        data: <String, Object?>{
          'status': status,
          if (winnerSlot != null) 'winnerSlot': winnerSlot,
          if (sets != null)
            'sets': sets.map((s) => s.toJson()).toList(growable: false),
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> updateProposal({
    required int tourKey,
    required int matchKey,
    required String status,
    int? winnerSlot,
    List<SetScoreInput>? sets,
  }) async {
    try {
      await _dio.patch<Map<String, Object?>>(
        '/tournaments/portal/$tourKey/matches/$matchKey/proposal',
        data: <String, Object?>{
          'status': status,
          if (winnerSlot != null) 'winnerSlot': winnerSlot,
          if (sets != null)
            'sets': sets.map((s) => s.toJson()).toList(growable: false),
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> deleteProposal({
    required int tourKey,
    required int matchKey,
  }) async {
    try {
      await _dio.delete<Map<String, Object?>>(
        '/tournaments/portal/$tourKey/matches/$matchKey/proposal',
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> confirmProposal({
    required int tourKey,
    required int matchKey,
  }) async {
    try {
      await _dio.post<Map<String, Object?>>(
        '/tournaments/portal/$tourKey/matches/$matchKey/proposal/confirm',
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> disputeProposal({
    required int tourKey,
    required int matchKey,
    required String disputeReason,
  }) async {
    try {
      await _dio.post<Map<String, Object?>>(
        '/tournaments/portal/$tourKey/matches/$matchKey/proposal/dispute',
        data: <String, Object?>{'disputeReason': disputeReason.trim()},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}
