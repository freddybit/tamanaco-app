import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Abstraction over secure JWT persistence so repositories/interceptors can be
/// unit tested without platform channels.
abstract interface class TokenStore {
  Future<String?> readToken();
  Future<void> writeToken(String token);
  Future<void> clearToken();
}

/// Device-encrypted JWT storage backed by Keychain (iOS) / Keystore (Android).
final class SecureTokenStore implements TokenStore {
  SecureTokenStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const String _jwtKey = 'tamanaco_jwt_access_token';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> readToken() => _storage.read(key: _jwtKey);

  @override
  Future<void> writeToken(String token) => _storage.write(key: _jwtKey, value: token);

  @override
  Future<void> clearToken() => _storage.delete(key: _jwtKey);
}
