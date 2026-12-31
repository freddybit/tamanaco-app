import 'package:flutter/foundation.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../data/dtos/profile_dtos.dart';
import '../../data/repositories/profile_repository.dart';
import '../../data/services/profile_photo_picker_service.dart';
import '../../domain/models/player_profile.dart';

/// MVVM ViewModel for self-service player profile, stats, streaks, and match history.
final class ProfileViewModel extends ChangeNotifier {
  ProfileViewModel({
    required this._repository,
    ProfilePhotoPicker? photoPicker,
  }) : _photoPicker = photoPicker ?? DeviceProfilePhotoPicker();

  final ProfileRepository _repository;
  final ProfilePhotoPicker _photoPicker;

  ViewStatus _status = ViewStatus.loading;
  PlayerProfile? _profile;
  PlayerMatchHistory? _history;
  List<PlayerPlaceOption> _places = const <PlayerPlaceOption>[];
  List<PlayerClubOption> _clubs = const <PlayerClubOption>[];
  bool _isFromCache = false;
  bool _isFetching = false;
  DateTime? _cachedAt;
  bool _isMutating = false;
  String? _errorMessage;
  String? _mutationError;

  ViewStatus get status => _status;
  PlayerProfile? get profile => _profile;
  PlayerMatchHistory? get history => _history;
  List<PlayerPlaceOption> get places => _places;
  List<PlayerClubOption> get clubs => _clubs;
  bool get isFromCache => _isFromCache;
  DateTime? get cachedAt => _cachedAt;
  bool get isMutating => _isMutating;
  String? get errorMessage => _errorMessage;
  String? get mutationError => _mutationError;

  Future<void> load() async {
    if (_isFetching) return;
    _isFetching = true;
    _status = ViewStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final snapshot = await _repository.fetchMyProfileSnapshot();
      _profile = snapshot.profile;
      _history = snapshot.history;
      _places = snapshot.places;
      _clubs = snapshot.clubs;
      _isFromCache = snapshot.isFromCache;
      _cachedAt = snapshot.cachedAt;
      _status = ViewStatus.success;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _status = ViewStatus.error;
    } catch (_) {
      _errorMessage = 'No se pudo cargar tu perfil. Intenta de nuevo.';
      _status = ViewStatus.error;
    } finally {
      _isFetching = false;
      notifyListeners();
    }
  }

  Future<UploadedPlayerPhoto?> pickAndUploadPhoto({
    required ProfilePhotoSource source,
    void Function(
      PhotoUploadStage stage,
      double progress,
      Uint8List? previewBytes,
    )? onStateChanged,
  }) async {
    onStateChanged?.call(PhotoUploadStage.compressing, 0, null);
    try {
      final compressed = await _photoPicker.pickAndCompress(source);
      if (compressed == null) {
        onStateChanged?.call(PhotoUploadStage.idle, 0, null);
        return null;
      }

      onStateChanged?.call(PhotoUploadStage.uploading, 0, compressed.bytes);
      final uploaded = await _repository.uploadPlayerPhoto(
        bytes: compressed.bytes,
        onProgress: (progress) => onStateChanged?.call(
          PhotoUploadStage.uploading,
          progress,
          compressed.bytes,
        ),
      );
      onStateChanged?.call(PhotoUploadStage.done, 1.0, compressed.bytes);
      return uploaded;
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        kind: ApiErrorKind.unknown,
        message: 'No se pudo subir la fotografía.',
      );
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
    } catch (_) {
      _mutationError = 'No se pudo actualizar tu perfil.';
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
    } catch (_) {
      _mutationError = 'No se pudo dar de baja tu perfil.';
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
    _places = const <PlayerPlaceOption>[];
    _clubs = const <PlayerClubOption>[];
    _isFromCache = false;
    _isFetching = false;
    _cachedAt = null;
    _errorMessage = null;
    _mutationError = null;
    _status = ViewStatus.loading;
    notifyListeners();
  }
}
