import 'package:flutter/foundation.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../data/repositories/finances_repository.dart';
import '../../domain/models/player_account.dart';

/// Period filter presets aligned with `front-tamanaco` (`period-presets.util.ts`).
enum StatementPeriodPreset { all, thisMonth, last30Days, thisYear }

/// MVVM ViewModel for **Mi Estado de Cuenta** (strictly read-only).
final class FinancesViewModel extends ChangeNotifier {
  FinancesViewModel({required this._repository});

  final FinancesRepository _repository;

  ViewStatus _status = ViewStatus.loading;
  PlayerSelfAccount? _account;
  StatementPeriodPreset _selectedPeriod = StatementPeriodPreset.all;
  bool _isFromCache = false;
  bool _isFetching = false;
  DateTime? _cachedAt;
  String? _errorMessage;

  ViewStatus get status => _status;
  PlayerSelfAccount? get account => _account;
  StatementPeriodPreset get selectedPeriod => _selectedPeriod;
  bool get isFromCache => _isFromCache;
  DateTime? get cachedAt => _cachedAt;
  String? get errorMessage => _errorMessage;

  static ({String? fromDate, String? toDate}) computeRange(
    StatementPeriodPreset preset, [
    DateTime? now,
  ]) {
    if (preset == StatementPeriodPreset.all) {
      return (fromDate: null, toDate: null);
    }
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final DateTime start = switch (preset) {
      StatementPeriodPreset.thisMonth => DateTime(today.year, today.month, 1),
      StatementPeriodPreset.last30Days =>
        today.subtract(const Duration(days: 29)),
      StatementPeriodPreset.thisYear => DateTime(today.year, 1, 1),
      StatementPeriodPreset.all => today,
    };
    return (fromDate: _isoDate(start), toDate: _isoDate(today));
  }

  static String _isoDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Future<void> selectPeriod(StatementPeriodPreset preset) async {
    if (_selectedPeriod == preset && _account != null && !_isFetching) {
      return;
    }
    _selectedPeriod = preset;
    await load();
  }

  Future<void> load() async {
    if (_isFetching) return;
    _isFetching = true;
    _status = ViewStatus.loading;
    _errorMessage = null;
    notifyListeners();

    final range = computeRange(_selectedPeriod);
    try {
      final snapshot = await _repository.fetchMyAccount(
        fromDate: range.fromDate,
        toDate: range.toDate,
      );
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
    _selectedPeriod = StatementPeriodPreset.all;
    _isFromCache = false;
    _isFetching = false;
    _cachedAt = null;
    _errorMessage = null;
    _status = ViewStatus.loading;
    notifyListeners();
  }
}
