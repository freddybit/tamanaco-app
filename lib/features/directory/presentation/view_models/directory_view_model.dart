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
  String _search = '';
  String? _sexFilter;
  bool _isFromCache = false;
  DateTime? _cachedAt;
  String? _errorMessage;

  ViewStatus get status => _status;
  List<DirectoryPlayer> get players => _players;
  String get search => _search;
  String? get sexFilter => _sexFilter;
  bool get isFromCache => _isFromCache;
  DateTime? get cachedAt => _cachedAt;
  String? get errorMessage => _errorMessage;

  Future<void> load() async {
    _status = ViewStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _repository.fetchPlayers(
        search: _search,
        sex: _sexFilter,
      );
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

  Future<void> applyFilters({String? search, String? sexFilter}) async {
    if (search != null) {
      _search = search;
    }
    _sexFilter = sexFilter;
    await load();
  }

  Future<void> clearFilters() async {
    _search = '';
    _sexFilter = null;
    await load();
  }

  DirectoryRepository get repository => _repository;
}
