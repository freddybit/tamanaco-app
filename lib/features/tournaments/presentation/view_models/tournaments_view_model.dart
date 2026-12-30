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
  ViewStatus _status = ViewStatus.loading;
  List<PortalTournamentSummary> _myTournaments =
      const <PortalTournamentSummary>[];
  List<PortalTournamentSummary> _exploreTournaments =
      const <PortalTournamentSummary>[];
  bool _isFromCache = false;
  DateTime? _cachedAt;
  String? _errorMessage;

  TournamentsTab get activeTab => _activeTab;
  ViewStatus get status => _status;
  List<PortalTournamentSummary> get myTournaments => _myTournaments;
  List<PortalTournamentSummary> get currentList =>
      _activeTab == TournamentsTab.my ? _myTournaments : _exploreTournaments;
  bool get isFromCache => _isFromCache;
  DateTime? get cachedAt => _cachedAt;
  String? get errorMessage => _errorMessage;
  TournamentsRepository get repository => _repository;

  Future<void> selectTab(TournamentsTab tab) async {
    if (_activeTab == tab) return;
    _activeTab = tab;
    await load();
  }

  Future<void> load() async {
    _status = ViewStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = _activeTab == TournamentsTab.my
          ? await _repository.fetchMyTournaments()
          : await _repository.fetchExploreTournaments();

      if (_activeTab == TournamentsTab.my) {
        _myTournaments = result.tournaments;
      } else {
        _exploreTournaments = result.tournaments;
      }
      _isFromCache = result.isFromCache;
      _cachedAt = result.cachedAt;
      _status = result.tournaments.isEmpty ? ViewStatus.empty : ViewStatus.success;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _status = ViewStatus.error;
    } catch (_) {
      _errorMessage = 'No se pudieron cargar los torneos.';
      _status = ViewStatus.error;
    } finally {
      notifyListeners();
    }
  }
}
