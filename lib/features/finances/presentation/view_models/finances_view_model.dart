import 'package:flutter/foundation.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../data/repositories/finances_repository.dart';
import '../../domain/models/player_account.dart';

/// MVVM ViewModel for **Mi Estado de Cuenta** (strictly read-only).
final class FinancesViewModel extends ChangeNotifier {
  FinancesViewModel({required this._repository});

  final FinancesRepository _repository;

  ViewStatus _status = ViewStatus.loading;
  PlayerSelfAccount? _account;
  bool _isFromCache = false;
  bool _isFetching = false;
  DateTime? _cachedAt;
  String? _errorMessage;

  ViewStatus get status => _status;
  PlayerSelfAccount? get account => _account;
  bool get isFromCache => _isFromCache;
  DateTime? get cachedAt => _cachedAt;
  String? get errorMessage => _errorMessage;

  Future<void> load() async {
    if (_isFetching) return;
    _isFetching = true;
    _status = ViewStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final snapshot = await _repository.fetchMyAccount();
      _account = snapshot.account;
      _isFromCache = snapshot.isFromCache;
      _cachedAt = snapshot.cachedAt;
      _status = ViewStatus.success;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _status = ViewStatus.error;
    } catch (_) {
      _errorMessage = 'No se pudo cargar tu estado de cuenta. Intenta de nuevo.';
      _status = ViewStatus.error;
    } finally {
      _isFetching = false;
      notifyListeners();
    }
  }

  void clear() {
    _account = null;
    _isFromCache = false;
    _isFetching = false;
    _cachedAt = null;
    _errorMessage = null;
    _status = ViewStatus.loading;
    notifyListeners();
  }
}
