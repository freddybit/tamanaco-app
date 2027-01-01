import 'package:flutter/foundation.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../data/repositories/directory_repository.dart';
import '../../domain/models/directory_player.dart';

/// MVVM ViewModel for the public read-only players directory.
final class DirectoryViewModel extends ChangeNotifier {
  DirectoryViewModel({required this._repository});

  final DirectoryRepository _repository;

  ViewStatus _status = ViewStatus.loading;
  List<DirectoryPlayer> _players = const <DirectoryPlayer>[];
  List<DirectoryClub> _clubs = const <DirectoryClub>[];
  bool _clubsLoaded = false;
  String _search = '';
  String? _sexFilter;
  int? _clubFilter;
  bool _isFromCache = false;
  DateTime? _cachedAt;
  String? _errorMessage;

  ViewStatus get status => _status;
  List<DirectoryPlayer> get players => _players;
  List<DirectoryClub> get clubs => _clubs;
  String get search => _search;
  String? get sexFilter => _sexFilter;
  int? get clubFilter => _clubFilter;
  int get activeFilterCount =>
      (_sexFilter != null ? 1 : 0) + (_clubFilter != null ? 1 : 0);
  bool get hasActiveFilters =>
      _search.trim().isNotEmpty || _sexFilter != null || _clubFilter != null;
  bool get isFromCache => _isFromCache;
  DateTime? get cachedAt => _cachedAt;
  String? get errorMessage => _errorMessage;

  Future<void> load() async {
    _status = ViewStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final resultFuture = _repository.fetchPlayers(
        search: _search,
        sex: _sexFilter,
        clubKey: _clubFilter,
      );
      if (!_clubsLoaded) {
        final clubs = await _repository.fetchClubs();
        _clubs = clubs;
        _clubsLoaded = true;
      }
      final result = await resultFuture;
      _players = result.players;
      _isFromCache = result.isFromCache;
      _cachedAt = result.cachedAt;
      _status = _players.isEmpty ? ViewStatus.empty : ViewStatus.success;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _status = ViewStatus.error;
    } catch (_) {
      _errorMessage = 'No se pudo cargar el directorio de jugadores.';
      _status = ViewStatus.error;
    } finally {
      notifyListeners();
    }
  }

  Future<void> applyFilters({
    String? search,
    String? sexFilter,
    int? clubFilter,
    bool updateSex = false,
    bool updateClub = false,
  }) async {
    if (search != null) {
      _search = search;
    }
    if (updateSex) {
      _sexFilter = sexFilter;
    } else if (sexFilter != null) {
      _sexFilter = sexFilter;
    }
    if (updateClub) {
      _clubFilter = clubFilter;
    } else if (clubFilter != null) {
      _clubFilter = clubFilter;
    }
    await load();
  }

  Future<void> clearFilters() async {
    _search = '';
    _sexFilter = null;
    _clubFilter = null;
    await load();
  }

  DirectoryRepository get repository => _repository;
}
