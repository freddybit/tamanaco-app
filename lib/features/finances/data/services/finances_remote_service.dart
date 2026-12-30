import 'package:dio/dio.dart';

import '../../../../core/network/api_exception.dart';
import '../../domain/models/player_account.dart';

/// Strictly read-only HTTP service for `GET /finances/my-account/statement`.
/// Export PDF, charges, and payment registration are intentionally excluded.
class FinancesRemoteService {
  const FinancesRemoteService({required this._dio});

  final Dio _dio;

  Future<PlayerSelfAccount> getMyAccount({
    String? fromDate,
    String? toDate,
  }) async {
    try {
      final query = <String, Object?>{
        if (fromDate != null && fromDate.isNotEmpty) 'fromDate': fromDate,
        if (toDate != null && toDate.isNotEmpty) 'toDate': toDate,
      };
      final response = await _dio.get<Map<String, Object?>>(
        '/finances/my-account/statement',
        queryParameters: query.isEmpty ? null : query,
      );
      final data = response.data;
      if (data == null) {
        throw const ApiException(
          kind: ApiErrorKind.notFound,
          message: 'No se encontró una cuenta financiera asociada.',
          statusCode: 404,
        );
      }
      return PlayerSelfAccount.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        kind: ApiErrorKind.unknown,
        message: 'No se pudo procesar el estado de cuenta. Intenta nuevamente.',
      );
    }
  }
}
