import 'package:flutter/foundation.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../data/dtos/profile_dtos.dart';
import '../../data/repositories/profile_repository.dart';
import '../../domain/models/player_profile.dart';

/// MVVM ViewModel for self-service player profile, stats, streaks, and match history.
final class ProfileViewModel extends ChangeNotifier {
  ProfileViewModel({required this._repository});

  final ProfileRepository _repository;

  ViewStatus _status = ViewStatus.loading;
  PlayerProfile? _profile;
  PlayerMatchHistory? _history;
  bool _isFromCache = false;
  DateTime? _cachedAt;
  bool _isMutating = false;
  String? _errorMessage;
  String? _mutationError;

  ViewStatus get status => _status;
  PlayerProfile? get profile => _profile;
  PlayerMatchHistory? get history => _history;
  bool get isFromCache => _isFromCache;
  DateTime? get cachedAt => _cachedAt;
  bool get isMutating => _isMutating;
  String? get errorMessage => _errorMessage;
  String? get mutationError => _mutationError;

  Future<void> load() async {
    _status = ViewStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final snapshot = await _repository.fetchMyProfileSnapshot();
      _profile = snapshot.profile;
      _history = snapshot.history;
      _isFromCache = snapshot.isFromCache;
      _cachedAt = snapshot.cachedAt;
      _status = ViewStatus.success;
      notifyListeners();
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _status = ViewStatus.error;
      notifyListeners();
    }
  }

  Future<bool> updateProfile(UpdateMyProfileRequestDto request) async {
    _isMutating = true;
    _mutationError = null;
    notifyListeners();

    try {
      final updated = await _repository.updateMyProfile(request);
      _profile = updated;
      _isFromCache = false;
      _cachedAt = null;
      _isMutating = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _mutationError = e.message;
      _isMutating = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deactivateProfile(String currentPassword) async {
    _isMutating = true;
    _mutationError = null;
    notifyListeners();

    try {
      await _repository.deactivateMyProfile(currentPassword);
      _isMutating = false;
      clear();
      return true;
    } on ApiException catch (e) {
      _mutationError = e.message;
      _isMutating = false;
      notifyListeners();
      return false;
    }
  }

  void clearMutationError() {
    if (_mutationError != null) {
      _mutationError = null;
      notifyListeners();
    }
  }

  void clear() {
    _profile = null;
    _history = null;
    _isFromCache = false;
    _cachedAt = null;
    _errorMessage = null;
    _mutationError = null;
    _status = ViewStatus.loading;
    notifyListeners();
  }
}
