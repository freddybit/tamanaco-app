import 'package:flutter/foundation.dart';

import '../../../../core/network/api_exception.dart';
import '../../data/repositories/auth_repository.dart';
import '../../domain/models/auth_user.dart';

enum AuthStatus { initializing, unauthenticated, authenticated }

/// ViewModel managing authentication lifecycle for the entire app.
///
/// Follows the official Flutter MVVM pattern: exposes immutable state getters
/// and async commands without importing widgets or `BuildContext`.
final class AuthViewModel extends ChangeNotifier {
  AuthViewModel({
    required this._repository,
    this._onBeforeLogout,
  });

  final AuthRepository _repository;
  final Future<void> Function()? _onBeforeLogout;

  AuthStatus _status = AuthStatus.initializing;
  AuthUser? _currentUser;
  bool _isBusy = false;
  bool _isFromCache = false;
  DateTime? _cachedAt;
  String? _errorMessage;

  AuthStatus get status => _status;
  AuthUser? get currentUser => _currentUser;
  bool get isAuthenticated => _status == AuthStatus.authenticated && _currentUser != null;
  bool get isBusy => _isBusy;
  bool get isFromCache => _isFromCache;
  DateTime? get cachedAt => _cachedAt;
  String? get errorMessage => _errorMessage;

  Future<void> restoreSession() async {
    _status = AuthStatus.initializing;
    _errorMessage = null;
    notifyListeners();

    try {
      final restored = await _repository.restoreSession();
      if (restored == null) {
        _setUnauthenticated();
      } else {
        _currentUser = restored.user;
        _isFromCache = restored.isFromCache;
        _cachedAt = restored.cachedAt;
        _status = AuthStatus.authenticated;
        notifyListeners();
      }
    } on ApiException catch (e) {
      if (e.kind == ApiErrorKind.unauthorized) {
        _setUnauthenticated(error: e.message);
      } else {
        // Transient error with no cached user: keep token on disk, let user retry.
        _errorMessage = e.message;
        _status = AuthStatus.unauthenticated;
        notifyListeners();
      }
    }
  }

  Future<bool> login({
    required String identifier,
    required String password,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final user = await _repository.login(
        identifier: identifier,
        password: password,
      );
      _currentUser = user;
      _isFromCache = false;
      _cachedAt = null;
      _status = AuthStatus.authenticated;
      _isBusy = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _isBusy = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateEmail({
    required String currentPassword,
    required String newEmail,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final updated = await _repository.updateMyEmail(
        currentPassword: currentPassword,
        newEmail: newEmail,
      );
      _currentUser = updated;
      _isFromCache = false;
      _cachedAt = null;
      _isBusy = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _isBusy = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updatePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repository.updateMyPassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      _isBusy = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _isBusy = false;
      notifyListeners();
      return false;
    }
  }

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    final beforeLogout = _onBeforeLogout;
    if (beforeLogout != null) {
      try {
        await beforeLogout();
      } catch (e) {
        debugPrint('onBeforeLogout callback error: $e');
      }
    }
    await _repository.clearSession();
    _setUnauthenticated();
  }

  /// Called by [DioClient] whenever the backend responds with HTTP `401`.
  void handleUnauthorized() {
    _setUnauthenticated(error: 'Tu sesión expiró. Inicia sesión nuevamente.');
  }

  void _setUnauthenticated({String? error}) {
    _currentUser = null;
    _isFromCache = false;
    _cachedAt = null;
    _isBusy = false;
    _errorMessage = error;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }
}
