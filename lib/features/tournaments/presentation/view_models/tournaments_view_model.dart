import 'package:flutter/foundation.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../data/repositories/tournaments_repository.dart';
import '../../domain/models/portal_tournament.dart';

enum TournamentsTab { my, explore }

/// MVVM ViewModel for **Mis Torneos** and **Explorar Torneos**.
final class TournamentsViewModel extends ChangeNotifier {
  TournamentsViewModel({required this._repository});

  final TournamentsRepository _repository;

  TournamentsTab _activeTab = TournamentsTab.my;

  List<PortalTournamentSummary> _myTournaments =
      const <PortalTournamentSummary>[];
  List<PortalTournamentSummary> _exploreTournaments =
      const <PortalTournamentSummary>[];

  ViewStatus _myStatus = ViewStatus.loading;
  ViewStatus _exploreStatus = ViewStatus.loading;

  bool _myLoaded = false;
  bool _exploreLoaded = false;

  bool _isLoadingMy = false;
  bool _isLoadingExplore = false;

  bool _myIsFromCache = false;
  bool _exploreIsFromCache = false;

  DateTime? _myCachedAt;
  DateTime? _exploreCachedAt;

  String? _myErrorMessage;
  String? _exploreErrorMessage;

  TournamentsTab get activeTab => _activeTab;
  ViewStatus get status => statusForTab(_activeTab);
  List<PortalTournamentSummary> get myTournaments => _myTournaments;
  List<PortalTournamentSummary> get exploreTournaments => _exploreTournaments;
  List<PortalTournamentSummary> get currentList => listForTab(_activeTab);
  bool get isFromCache =>
      _activeTab == TournamentsTab.my ? _myIsFromCache : _exploreIsFromCache;
  DateTime? get cachedAt =>
      _activeTab == TournamentsTab.my ? _myCachedAt : _exploreCachedAt;
  String? get errorMessage => errorForTab(_activeTab);
  TournamentsRepository get repository => _repository;

  List<PortalTournamentSummary> listForTab(TournamentsTab tab) =>
      tab == TournamentsTab.my ? _myTournaments : _exploreTournaments;

  ViewStatus statusForTab(TournamentsTab tab) =>
      tab == TournamentsTab.my ? _myStatus : _exploreStatus;

  String? errorForTab(TournamentsTab tab) =>
      tab == TournamentsTab.my ? _myErrorMessage : _exploreErrorMessage;

  bool hasLoadedTab(TournamentsTab tab) =>
      tab == TournamentsTab.my ? _myLoaded : _exploreLoaded;

  Future<void> selectTab(TournamentsTab tab) async {
    final changed = _activeTab != tab;
    if (changed) {
      _activeTab = tab;
      notifyListeners();
    }
    if (!hasLoadedTab(tab) || statusForTab(tab) == ViewStatus.error) {
      await loadTab(tab);
    }
  }

  Future<void> load() async {
    final otherTab = _activeTab == TournamentsTab.my
        ? TournamentsTab.explore
        : TournamentsTab.my;
    if (!hasLoadedTab(otherTab)) {
      await Future.wait<void>(<Future<void>>[
        loadTab(_activeTab),
        loadTab(otherTab),
      ]);
      return;
    }
    await loadTab(_activeTab);
  }

  Future<void> loadTab(TournamentsTab tab) async {
    final isMy = tab == TournamentsTab.my;
    if (isMy ? _isLoadingMy : _isLoadingExplore) return;

    if (isMy) {
      _isLoadingMy = true;
      _myStatus = ViewStatus.loading;
      _myErrorMessage = null;
    } else {
      _isLoadingExplore = true;
      _exploreStatus = ViewStatus.loading;
      _exploreErrorMessage = null;
    }
    notifyListeners();

    try {
      final result = isMy
          ? await _repository.fetchMyTournaments()
          : await _repository.fetchExploreTournaments();

      final nextStatus =
          result.tournaments.isEmpty ? ViewStatus.empty : ViewStatus.success;
      if (isMy) {
        _myTournaments = result.tournaments;
        _myIsFromCache = result.isFromCache;
        _myCachedAt = result.cachedAt;
        _myStatus = nextStatus;
        _myLoaded = true;
      } else {
        _exploreTournaments = result.tournaments;
        _exploreIsFromCache = result.isFromCache;
        _exploreCachedAt = result.cachedAt;
        _exploreStatus = nextStatus;
        _exploreLoaded = true;
      }
    } on ApiException catch (e) {
      if (isMy) {
        _myErrorMessage = e.message;
        _myStatus = ViewStatus.error;
        _myLoaded = true;
      } else {
        _exploreErrorMessage = e.message;
        _exploreStatus = ViewStatus.error;
        _exploreLoaded = true;
      }
    } catch (_) {
      const fallbackMessage = 'No se pudieron cargar los torneos.';
      if (isMy) {
        _myErrorMessage = fallbackMessage;
        _myStatus = ViewStatus.error;
        _myLoaded = true;
      } else {
        _exploreErrorMessage = fallbackMessage;
        _exploreStatus = ViewStatus.error;
        _exploreLoaded = true;
      }
    } finally {
      if (isMy) {
        _isLoadingMy = false;
      } else {
        _isLoadingExplore = false;
      }
      notifyListeners();
    }
  }
}
