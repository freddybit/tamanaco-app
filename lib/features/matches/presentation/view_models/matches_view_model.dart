import 'package:flutter/foundation.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../data/repositories/matches_repository.dart';
import '../../domain/models/pending_results.dart';

/// MVVM ViewModel for **Resultados pendientes** and live bottom-nav badge count.
final class MatchesViewModel extends ChangeNotifier {
  MatchesViewModel({required this._repository});

  final MatchesRepository _repository;

  ViewStatus _status = ViewStatus.loading;
  PendingResultsPayload _payload = const PendingResultsPayload.empty();
  bool _isFromCache = false;
  DateTime? _cachedAt;
  bool _isMutating = false;
  String? _errorMessage;
  String? _actionError;

  ViewStatus get status => _status;
  PendingResultsPayload get payload => _payload;
  int get totalActionable => _payload.totalActionable;
  bool get isFromCache => _isFromCache;
  DateTime? get cachedAt => _cachedAt;
  bool get isMutating => _isMutating;
  String? get errorMessage => _errorMessage;
  String? get actionError => _actionError;

  Future<void> load() async {
    _status = ViewStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _repository.fetchPendingResults();
      _payload = result.payload;
      _isFromCache = result.isFromCache;
      _cachedAt = result.cachedAt;
      _status = _payload.isEmpty ? ViewStatus.empty : ViewStatus.success;
      notifyListeners();
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _status = ViewStatus.error;
      notifyListeners();
    }
  }

  Future<bool> confirmProposal(PendingResultItem item) async {
    return _runMutation(() => _repository.confirmProposal(
          tourKey: item.tourKey,
          matchKey: item.matchKey,
        ));
  }

  Future<bool> disputeProposal(PendingResultItem item, String reason) async {
    return _runMutation(() => _repository.disputeProposal(
          tourKey: item.tourKey,
          matchKey: item.matchKey,
          disputeReason: reason,
        ));
  }

  Future<bool> deleteProposal(PendingResultItem item) async {
    return _runMutation(() => _repository.deleteProposal(
          tourKey: item.tourKey,
          matchKey: item.matchKey,
        ));
  }

  Future<bool> _runMutation(Future<void> Function() action) async {
    _isMutating = true;
    _actionError = null;
    notifyListeners();

    try {
      await action();
      _isMutating = false;
      await load();
      return true;
    } on ApiException catch (e) {
      _actionError = e.message;
      _isMutating = false;
      notifyListeners();
      return false;
    }
  }

  void clear() {
    _payload = const PendingResultsPayload.empty();
    _isFromCache = false;
    _cachedAt = null;
    _errorMessage = null;
    _actionError = null;
    _status = ViewStatus.loading;
    notifyListeners();
  }
}
