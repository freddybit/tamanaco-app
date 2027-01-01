import 'package:flutter/foundation.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../data/repositories/matches_repository.dart';
import '../../domain/models/pending_results.dart';

enum MatchesTab { toPlay, results }

/// MVVM ViewModel for **Partidos** (**Por jugar** + **Resultados** tabs) and
/// live bottom-nav actionable badge count.
final class MatchesViewModel extends ChangeNotifier {
  MatchesViewModel({required this._repository});

  final MatchesRepository _repository;

  MatchesTab _activeTab = MatchesTab.toPlay;
  bool _isLoading = false;
  bool _hasLoaded = false;
  PendingResultsPayload _payload = const PendingResultsPayload.empty();
  List<UpcomingMatchItem> _upcomingMatches = const <UpcomingMatchItem>[];
  int? _selectedTourKey;
  bool _isFromCache = false;
  DateTime? _cachedAt;
  bool _isMutating = false;
  String? _errorMessage;
  String? _actionError;

  MatchesTab get activeTab => _activeTab;
  PendingResultsPayload get payload => _payload;
  List<UpcomingMatchItem> get upcomingMatches => _upcomingMatches;
  int? get selectedTourKey => _selectedTourKey;
  int get activeFilterCount => _selectedTourKey != null ? 1 : 0;
  bool get hasActiveFilters => _selectedTourKey != null;

  List<UpcomingTournamentFilter> get availableUpcomingTournaments {
    final grouped = <int, ({String name, int count, String? primaryColor})>{};
    for (final match in _upcomingMatches) {
      final existing = grouped[match.tourKey];
      if (existing == null) {
        grouped[match.tourKey] = (
          name: match.tourName,
          count: 1,
          primaryColor: match.primaryColor,
        );
      } else {
        grouped[match.tourKey] = (
          name: existing.name,
          count: existing.count + 1,
          primaryColor: existing.primaryColor ?? match.primaryColor,
        );
      }
    }
    final list = grouped.entries
        .map(
          (entry) => UpcomingTournamentFilter(
            tourKey: entry.key,
            tourName: entry.value.name,
            matchCount: entry.value.count,
            primaryColor: entry.value.primaryColor,
          ),
        )
        .toList();
    list.sort((a, b) {
      final nameCmp = a.tourName.toLowerCase().compareTo(b.tourName.toLowerCase());
      if (nameCmp != 0) return nameCmp;
      return a.tourKey.compareTo(b.tourKey);
    });
    return List<UpcomingTournamentFilter>.unmodifiable(list);
  }

  List<UpcomingMatchItem> get filteredUpcomingMatches {
    final filterKey = _selectedTourKey;
    if (filterKey == null) return _upcomingMatches;
    return _upcomingMatches
        .where((m) => m.tourKey == filterKey)
        .toList(growable: false);
  }

  int get toPlayCount => _upcomingMatches.length;
  int get totalActionable => _payload.totalActionable;
  bool get isFromCache => _isFromCache;
  DateTime? get cachedAt => _cachedAt;
  bool get isMutating => _isMutating;
  String? get errorMessage => _errorMessage;
  String? get actionError => _actionError;

  ViewStatus get status => statusForTab(_activeTab);

  ViewStatus statusForTab(MatchesTab tab) {
    if (_isLoading || !_hasLoaded) {
      return ViewStatus.loading;
    }
    if (_errorMessage != null &&
        _upcomingMatches.isEmpty &&
        _payload.isEmpty) {
      return ViewStatus.error;
    }
    final isTabEmpty = tab == MatchesTab.toPlay
        ? _upcomingMatches.isEmpty
        : _payload.isEmpty;
    return isTabEmpty ? ViewStatus.empty : ViewStatus.success;
  }

  void selectTab(MatchesTab tab) {
    if (_activeTab == tab) return;
    _activeTab = tab;
    notifyListeners();
  }

  void selectTournamentFilter(int? tourKey) {
    final normalized =
        (tourKey != null && _upcomingMatches.any((m) => m.tourKey == tourKey))
            ? tourKey
            : null;
    if (_selectedTourKey == normalized) return;
    _selectedTourKey = normalized;
    notifyListeners();
  }

  void clearTournamentFilter() => selectTournamentFilter(null);

  void _reconcileSelectedTournament() {
    final current = _selectedTourKey;
    if (current != null &&
        !_upcomingMatches.any((m) => m.tourKey == current)) {
      _selectedTourKey = null;
    }
  }

  Future<void> load() async {
    if (_isLoading) return;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final resultsRes = await _repository.fetchPendingResults();
      _payload = resultsRes.payload;
      final activeProposalKeys = _payload.allMatchKeys;

      var fromCache = resultsRes.isFromCache;
      DateTime? cachedAt = resultsRes.cachedAt;

      try {
        final upcomingRes = await _repository.fetchUpcomingMatches(
          excludeMatchKeys: activeProposalKeys,
        );
        _upcomingMatches = upcomingRes.matches;
        _reconcileSelectedTournament();
        fromCache = fromCache || upcomingRes.isFromCache;
        cachedAt ??= upcomingRes.cachedAt;
      } on ApiException catch (e) {
        // Keep pending results visible even if my-tournaments fails transiently.
        _errorMessage = e.message;
      } catch (_) {
        _errorMessage ??= 'No se pudieron cargar los partidos por jugar.';
      }

      _isFromCache = fromCache;
      _cachedAt = cachedAt;
      _hasLoaded = true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _hasLoaded = true;
    } catch (_) {
      _errorMessage = 'No se pudieron cargar tus partidos.';
      _hasLoaded = true;
    } finally {
      _reconcileSelectedTournament();
      _isLoading = false;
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

  Future<bool> submitProposal({
    required int tourKey,
    required int matchKey,
    required String status,
    int? winnerSlot,
    List<SetScoreInput>? sets,
  }) async {
    return _runMutation(() => _repository.submitProposal(
          tourKey: tourKey,
          matchKey: matchKey,
          status: status,
          winnerSlot: winnerSlot,
          sets: sets,
        ));
  }

  Future<bool> updateProposal({
    required int tourKey,
    required int matchKey,
    required String status,
    int? winnerSlot,
    List<SetScoreInput>? sets,
  }) async {
    return _runMutation(() => _repository.updateProposal(
          tourKey: tourKey,
          matchKey: matchKey,
          status: status,
          winnerSlot: winnerSlot,
          sets: sets,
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
    } catch (_) {
      _actionError = 'Ocurrió un error al procesar la solicitud.';
      _isMutating = false;
      notifyListeners();
      return false;
    }
  }

  void clear() {
    _payload = const PendingResultsPayload.empty();
    _upcomingMatches = const <UpcomingMatchItem>[];
    _selectedTourKey = null;
    _isFromCache = false;
    _isLoading = false;
    _hasLoaded = false;
    _cachedAt = null;
    _errorMessage = null;
    _actionError = null;
    notifyListeners();
  }
}
