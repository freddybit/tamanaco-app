import 'player_profile.dart';

/// Selected state (`Estado`) and municipality (`Municipio`) keys for cascading
/// location dropdowns in Edit Profile.
final class PlaceCascadeSelection {
  const PlaceCascadeSelection({
    this.stateKey,
    this.municipalityKey,
  });

  final int? stateKey;
  final int? municipalityKey;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlaceCascadeSelection &&
          stateKey == other.stateKey &&
          municipalityKey == other.municipalityKey;

  @override
  int get hashCode => Object.hash(stateKey, municipalityKey);
}

/// Pure helper over `GET /place` entries (`País` -> `Estado` -> `Municipio`).
final class PlaceHierarchy {
  PlaceHierarchy(List<PlayerPlaceOption> places)
      : _places = List<PlayerPlaceOption>.unmodifiable(places) {
    _byKey = <int, PlayerPlaceOption>{
      for (final place in _places) place.placeKey: place,
    };
    final statesList = _places.where(isState).toList()..sort(_compareNames);
    _states = List<PlayerPlaceOption>.unmodifiable(statesList);
    _stateKeys = _states.map((s) => s.placeKey).toSet();
  }

  final List<PlayerPlaceOption> _places;
  late final Map<int, PlayerPlaceOption> _byKey;
  late final List<PlayerPlaceOption> _states;
  late final Set<int> _stateKeys;

  static bool isState(PlayerPlaceOption place) =>
      place.type.trim().toLowerCase() == 'estado';

  static bool isMunicipality(PlayerPlaceOption place) =>
      place.type.trim().toLowerCase() == 'municipio';

  /// Only `Estado` entries, sorted alphabetically (Spanish accent-aware).
  List<PlayerPlaceOption> get states => _states;

  /// Only `Municipio` entries belonging to [stateKey], sorted alphabetically.
  List<PlayerPlaceOption> municipalitiesForState(int? stateKey) {
    if (stateKey == null || !_stateKeys.contains(stateKey)) {
      return const <PlayerPlaceOption>[];
    }
    final list = _places
        .where((p) => isMunicipality(p) && p.parentPlaceKey == stateKey)
        .toList()
      ..sort(_compareNames);
    return List<PlayerPlaceOption>.unmodifiable(list);
  }

  /// Resolves initial `(stateKey, municipalityKey)` from a saved [savedPlaceKey]:
  /// - If [savedPlaceKey] is a `Municipio` whose parent is a valid `Estado`,
  ///   both are preselected.
  /// - If [savedPlaceKey] is a legacy `Estado`, selects it with `municipalityKey: null`.
  /// - Otherwise (`null`, `'País'`, or unknown), returns empty selection.
  PlaceCascadeSelection resolveInitialSelection(int? savedPlaceKey) {
    if (savedPlaceKey == null) {
      return const PlaceCascadeSelection();
    }
    final place = _byKey[savedPlaceKey];
    if (place == null) {
      return const PlaceCascadeSelection();
    }
    if (isMunicipality(place)) {
      final parentKey = place.parentPlaceKey;
      if (parentKey != null && _stateKeys.contains(parentKey)) {
        return PlaceCascadeSelection(
          stateKey: parentKey,
          municipalityKey: place.placeKey,
        );
      }
      return const PlaceCascadeSelection();
    }
    if (isState(place)) {
      return PlaceCascadeSelection(stateKey: place.placeKey);
    }
    return const PlaceCascadeSelection();
  }

  /// Clears [currentMunicipalityKey] when switching to a state that does not own it.
  PlaceCascadeSelection onStateChanged(
    int? newStateKey, {
    int? currentMunicipalityKey,
  }) {
    if (newStateKey == null || !_stateKeys.contains(newStateKey)) {
      return const PlaceCascadeSelection();
    }
    if (currentMunicipalityKey != null) {
      final current = _byKey[currentMunicipalityKey];
      if (current != null &&
          isMunicipality(current) &&
          current.parentPlaceKey == newStateKey) {
        return PlaceCascadeSelection(
          stateKey: newStateKey,
          municipalityKey: currentMunicipalityKey,
        );
      }
    }
    return PlaceCascadeSelection(stateKey: newStateKey);
  }

  /// Resolves the `place_placeKey` payload value for `PATCH /players/me`.
  ///
  /// - Municipality selected -> sends [municipalityKey].
  /// - Only state selected -> falls back to [stateKey] so the backend FK and
  ///   sheet round-trip remain consistent.
  /// - Neither selected -> sends `null` to clear saved location.
  static int? resolvePlaceKeyForSave({
    int? stateKey,
    int? municipalityKey,
  }) {
    return municipalityKey ?? stateKey;
  }

  static int _compareNames(PlayerPlaceOption a, PlayerPlaceOption b) {
    final normCmp = _normalizeForSort(a.name).compareTo(_normalizeForSort(b.name));
    if (normCmp != 0) return normCmp;
    final rawCmp = a.name.compareTo(b.name);
    if (rawCmp != 0) return rawCmp;
    return a.placeKey.compareTo(b.placeKey);
  }

  static String _normalizeForSort(String input) {
    final buffer = StringBuffer();
    final lower = input.trim().toLowerCase();
    for (final rune in lower.runes) {
      final ch = String.fromCharCode(rune);
      buffer.write(switch (ch) {
        'á' || 'à' || 'ä' || 'â' => 'a',
        'é' || 'è' || 'ë' || 'ê' => 'e',
        'í' || 'ì' || 'ï' || 'î' => 'i',
        'ó' || 'ò' || 'ö' || 'ô' => 'o',
        'ú' || 'ù' || 'ü' || 'û' => 'u',
        'ñ' => 'n',
        _ => ch,
      });
    }
    return buffer.toString();
  }
}
