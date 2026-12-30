import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamanaco_app/core/network/api_exception.dart';

void main() {
  RequestOptions req() => RequestOptions(path: '/test');

  test('maps 401 to unauthorized and non-transient', () {
    final err = DioException(
      requestOptions: req(),
      type: DioExceptionType.badResponse,
      response: Response<Object?>(
        requestOptions: req(),
        statusCode: 401,
        data: <String, Object?>{'message': 'Token expirado'},
      ),
    );

    final mapped = ApiException.fromDioException(err);
    expect(mapped.kind, ApiErrorKind.unauthorized);
    expect(mapped.statusCode, 401);
    expect(mapped.isTransient, isFalse);
    expect(mapped.message, 'Token expirado');
  });

  test('maps 403 to forbidden without being transient', () {
    final err = DioException(
      requestOptions: req(),
      type: DioExceptionType.badResponse,
      response: Response<Object?>(
        requestOptions: req(),
        statusCode: 403,
      ),
    );

    final mapped = ApiException.fromDioException(err);
    expect(mapped.kind, ApiErrorKind.forbidden);
    expect(mapped.statusCode, 403);
    expect(mapped.isTransient, isFalse);
  });

  test('maps network/timeout errors to transient statusCode 0', () {
    final err = DioException(
      requestOptions: req(),
      type: DioExceptionType.connectionTimeout,
    );

    final mapped = ApiException.fromDioException(err);
    expect(mapped.kind, ApiErrorKind.network);
    expect(mapped.statusCode, 0);
    expect(mapped.isTransient, isTrue);
  });

  test('maps 5xx errors to transient server kind', () {
    final err = DioException(
      requestOptions: req(),
      type: DioExceptionType.badResponse,
      response: Response<Object?>(
        requestOptions: req(),
        statusCode: 503,
      ),
    );

    final mapped = ApiException.fromDioException(err);
    expect(mapped.kind, ApiErrorKind.server);
    expect(mapped.statusCode, 503);
    expect(mapped.isTransient, isTrue);
  });

  test('joins NestJS validation message list into multiline string', () {
    final err = DioException(
      requestOptions: req(),
      type: DioExceptionType.badResponse,
      response: Response<Object?>(
        requestOptions: req(),
        statusCode: 400,
        data: <String, Object?>{
          'message': <String>['Campo requerido', 'Formato inválido'],
        },
      ),
    );

    final mapped = ApiException.fromDioException(err);
    expect(mapped.kind, ApiErrorKind.validation);
    expect(mapped.message, 'Campo requerido\nFormato inválido');
  });
}
