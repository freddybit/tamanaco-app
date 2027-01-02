import '../../../../core/network/json_parsers.dart';

/// Unified stats attached to `GET /players/me` and `GET /players/directory`.
final class PlayerStats {
  const PlayerStats({
    required this.matchesPlayed,
    required this.matchesWon,
    required this.matchesLost,
    required this.winStreak,
    required this.bestWinStreak,
  });

  final int matchesPlayed;
  final int matchesWon;
  final int matchesLost;
  final int winStreak;
  final int bestWinStreak;

  factory PlayerStats.fromJson(Map<String, Object?> json) {
    return PlayerStats(
      matchesPlayed: jsonInt(json['matchesPlayed']),
      matchesWon: jsonInt(json['matchesWon']),
      matchesLost: jsonInt(json['matchesLost']),
      winStreak: jsonInt(json['currentWinStreak'] ?? json['winStreak']),
      bestWinStreak: jsonInt(json['bestWinStreak']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'matchesPlayed': matchesPlayed,
        'matchesWon': matchesWon,
        'matchesLost': matchesLost,
        'currentWinStreak': winStreak,
        'bestWinStreak': bestWinStreak,
      };
}

final class PlayerIdentityDocument {
  const PlayerIdentityDocument({
    required this.type,
    required this.docNumber,
  });

  final String type;
  final String docNumber;

  String get formatted => '$type-$docNumber';

  factory PlayerIdentityDocument.fromJson(Map<String, Object?> json) {
    return PlayerIdentityDocument(
      type: jsonString(json['type'], 'V'),
      docNumber: jsonString(json['docNumber']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'type': type.trim(),
        'docNumber': docNumber.trim(),
      };
}

final class PlayerPhone {
  const PlayerPhone({
    required this.areaCode,
    required this.operatorCode,
    required this.phoneNumber,
  });

  final String areaCode;
  final String operatorCode;
  final String phoneNumber;

  String get formatted => '$areaCode $operatorCode-$phoneNumber';

  factory PlayerPhone.fromJson(Map<String, Object?> json) {
    return PlayerPhone(
      areaCode: jsonString(json['areaCode'], '+58'),
      operatorCode: jsonString(json['operatorCode']),
      phoneNumber: jsonString(json['phoneNumber']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'areaCode': areaCode.trim(),
        'operatorCode': operatorCode.trim(),
        'phoneNumber': phoneNumber.trim(),
      };
}

final class PlayerPlaceOption {
  const PlayerPlaceOption({
    required this.placeKey,
    required this.name,
    required this.type,
    this.parentPlaceKey,
  });

  final int placeKey;
  final String name;
  final String type;
  final int? parentPlaceKey;

  String get displayLabel => type.isNotEmpty ? '$name ($type)' : name;

  factory PlayerPlaceOption.fromJson(Map<String, Object?> json) {
    return PlayerPlaceOption(
      placeKey: jsonInt(json['placeKey']),
      name: jsonString(json['name'] ?? json['placeName']),
      type: jsonString(json['type']),
      parentPlaceKey: jsonNullableInt(json['place_placeKey']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'placeKey': placeKey,
        'name': name,
        'type': type,
        'place_placeKey': parentPlaceKey,
      };
}

final class PlayerClubOption {
  const PlayerClubOption({
    required this.clubKey,
    required this.clubName,
  });

  final int clubKey;
  final String clubName;

  factory PlayerClubOption.fromJson(Map<String, Object?> json) {
    return PlayerClubOption(
      clubKey: jsonInt(json['clubKey']),
      clubName: jsonString(json['clubName']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'clubKey': clubKey,
        'clubName': clubName,
      };
}

final class PlayerCategoryBadge {
  const PlayerCategoryBadge({
    required this.catKey,
    required this.categoryName,
    required this.rankingPoints,
    this.lastUpdate,
  });

  final int catKey;
  final String categoryName;
  final int rankingPoints;
  final String? lastUpdate;

  factory PlayerCategoryBadge.fromJson(Map<String, Object?> json) {
    final nested = jsonMap(json['tennisCategory']);
    if (nested != null) {
      return PlayerCategoryBadge(
        catKey: jsonInt(nested['catKey']),
        categoryName: jsonString(nested['categoryName']),
        rankingPoints: jsonInt(json['rankingPoints'] ?? json['rankingPosition']),
        lastUpdate: jsonNullableString(json['lastUpdate']),
      );
    }
    return PlayerCategoryBadge(
      catKey: jsonInt(json['catKey']),
      categoryName: jsonString(json['categoryName']),
      rankingPoints: jsonInt(json['rankingPoints'] ?? json['rankingPosition']),
      lastUpdate: jsonNullableString(json['lastUpdate']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'catKey': catKey,
        'categoryName': categoryName,
        'rankingPoints': rankingPoints,
        'lastUpdate': lastUpdate,
      };
}

/// Self-service player profile returned by `GET /players/me` and `PATCH /players/me`.
final class PlayerProfile {
  const PlayerProfile({
    required this.profileKey,
    required this.firstName,
    this.secondName,
    required this.firstLastname,
    this.secondLastname,
    this.birthday,
    required this.sex,
    this.photoOne,
    this.photoTwo,
    this.photoOneUrl,
    this.photoTwoUrl,
    this.placeKey,
    this.placeName,
    this.identityDocument,
    this.phones = const <PlayerPhone>[],
    this.clubs = const <PlayerClubOption>[],
    this.categories = const <PlayerCategoryBadge>[],
    required this.isActive,
    this.stats,
  });

  final int profileKey;
  final String firstName;
  final String? secondName;
  final String firstLastname;
  final String? secondLastname;
  final String? birthday;
  final String sex;
  final String? photoOne;
  final String? photoTwo;
  final String? photoOneUrl;
  final String? photoTwoUrl;
  final int? placeKey;
  final String? placeName;
  final PlayerIdentityDocument? identityDocument;
  final List<PlayerPhone> phones;
  final List<PlayerClubOption> clubs;
  final List<PlayerCategoryBadge> categories;
  final bool isActive;
  final PlayerStats? stats;

  String get fullName => <String?>[
        firstName,
        secondName,
        firstLastname,
        secondLastname,
      ]
          .whereType<String>()
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .join(' ');

  String? get formattedBirthday {
    final raw = birthday;
    if (raw == null || raw.trim().isEmpty) return null;
    return raw.length >= 10 ? raw.substring(0, 10) : raw;
  }

  /// Calculates completed years from [birthday] relative to [reference] (or now).
  int? ageAt([DateTime? reference]) {
    final raw = formattedBirthday;
    if (raw == null) return null;
    final dob = DateTime.tryParse(raw);
    if (dob == null) return null;
    final now = reference ?? DateTime.now();
    var years = now.year - dob.year;
    if (now.month < dob.month || (now.month == dob.month && now.day < dob.day)) {
      years -= 1;
    }
    return years >= 0 ? years : null;
  }

  int? get age => ageAt();

  factory PlayerProfile.fromJson(Map<String, Object?> json) {
    final statsRaw = jsonMap(json['stats']);
    final placeRaw = jsonMap(json['place']);
    final idDocRaw = jsonMap(json['identityDocument'] ?? json['identityDocuments']);

    String? placeName;
    if (placeRaw != null) {
      final parts = <String>[];
      Map<String, Object?>? cursor = placeRaw;
      var guard = 0;
      while (cursor != null && guard < 3) {
        final name = jsonNullableString(cursor['name'] ?? cursor['placeName']);
        if (name != null) parts.add(name);
        cursor = jsonMap(cursor['place']);
        guard++;
      }
      if (parts.isNotEmpty) {
        placeName = parts.join(', ');
      }
    }

    final clubEntries = <PlayerClubOption>[];
    for (final item in jsonMapList(json['playerClubs'])) {
      final clubMap = jsonMap(item['club']) ?? item;
      final club = PlayerClubOption.fromJson(clubMap);
      if (club.clubKey > 0) {
        clubEntries.add(club);
      }
    }
    if (clubEntries.isEmpty) {
      for (final item in jsonMapList(json['clubs'])) {
        final club = PlayerClubOption.fromJson(item);
        if (club.clubKey > 0) clubEntries.add(club);
      }
    }

    final catRawList = jsonMapList(json['playerTennisCategories']).isNotEmpty
        ? jsonMapList(json['playerTennisCategories'])
        : jsonMapList(json['categories']);

    final rawBirthday = jsonNullableString(json['birthday']);
    final normalizedBirthday =
        rawBirthday != null && rawBirthday.length >= 10
            ? rawBirthday.substring(0, 10)
            : rawBirthday;

    return PlayerProfile(
      profileKey: jsonInt(json['profileKey']),
      firstName: jsonString(json['firstName']),
      secondName: jsonNullableString(json['secondName']),
      firstLastname: jsonString(json['firstLastname']),
      secondLastname: jsonNullableString(json['secondLastname']),
      birthday: normalizedBirthday,
      sex: jsonString(json['sex']),
      photoOne: jsonNullableString(json['photoOne']),
      photoTwo: jsonNullableString(json['photoTwo']),
      photoOneUrl: jsonNullableString(json['photoOneUrl']) ??
          jsonNullableString(json['photoOne']),
      photoTwoUrl: jsonNullableString(json['photoTwoUrl']) ??
          jsonNullableString(json['photoTwo']),
      placeKey: jsonNullableInt(json['place_placeKey'] ?? placeRaw?['placeKey']),
      placeName: placeName,
      identityDocument: idDocRaw != null &&
              jsonNullableString(idDocRaw['docNumber']) != null
          ? PlayerIdentityDocument.fromJson(idDocRaw)
          : null,
      phones: jsonMapList(json['phones'])
          .map(PlayerPhone.fromJson)
          .toList(growable: false),
      clubs: clubEntries,
      categories: catRawList
          .map(PlayerCategoryBadge.fromJson)
          .where((c) => c.categoryName.isNotEmpty)
          .toList(growable: false),
      isActive: jsonBool(json['isActive'], true),
      stats: statsRaw != null ? PlayerStats.fromJson(statsRaw) : null,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'profileKey': profileKey,
        'firstName': firstName,
        'secondName': secondName,
        'firstLastname': firstLastname,
        'secondLastname': secondLastname,
        'birthday': birthday,
        'sex': sex,
        'photoOne': photoOne,
        'photoTwo': photoTwo,
        'photoOneUrl': photoOneUrl,
        'photoTwoUrl': photoTwoUrl,
        'place_placeKey': placeKey,
        if (placeName != null)
          'place': <String, Object?>{
            'placeKey': placeKey,
            'name': placeName,
          },
        if (identityDocument != null)
          'identityDocument': identityDocument!.toJson(),
        'phones': phones.map((p) => p.toJson()).toList(growable: false),
        'clubs': clubs.map((c) => c.toJson()).toList(growable: false),
        'categories': categories.map((c) => c.toJson()).toList(growable: false),
        'isActive': isActive,
        'stats': stats?.toJson(),
      };
}

final class PlayerMatchHistoryPerson {
  const PlayerMatchHistoryPerson({
    required this.profileKey,
    required this.fullName,
    required this.isActive,
  });

  final int profileKey;
  final String fullName;
  final bool isActive;

  factory PlayerMatchHistoryPerson.fromJson(Map<String, Object?> json) {
    return PlayerMatchHistoryPerson(
      profileKey: jsonInt(json['profileKey']),
      fullName: jsonString(json['fullName']),
      isActive: jsonBool(json['isActive'], true),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'profileKey': profileKey,
        'fullName': fullName,
        'isActive': isActive,
      };
}

final class PlayerMatchHistoryItem {
  const PlayerMatchHistoryItem({
    required this.matchKey,
    required this.tourKey,
    required this.tourName,
    required this.modality,
    required this.stageKey,
    required this.stageName,
    required this.status,
    required this.outcome,
    required this.isBye,
    required this.isWalkover,
    required this.isRetired,
    this.matchDate,
    this.partner,
    required this.opponents,
    required this.opponentLabel,
    required this.scoreFormatted,
    required this.setsFor,
    required this.setsAgainst,
    required this.gamesFor,
    required this.gamesAgainst,
  });

  final int matchKey;
  final int tourKey;
  final String tourName;
  final String modality;
  final int stageKey;
  final String stageName;
  final String status;
  final String outcome;
  final bool isBye;
  final bool isWalkover;
  final bool isRetired;
  final String? matchDate;
  final PlayerMatchHistoryPerson? partner;
  final List<PlayerMatchHistoryPerson> opponents;
  final String opponentLabel;
  final String scoreFormatted;
  final int setsFor;
  final int setsAgainst;
  final int gamesFor;
  final int gamesAgainst;

  factory PlayerMatchHistoryItem.fromJson(Map<String, Object?> json) {
    final partnerRaw = jsonMap(json['partner']);

    return PlayerMatchHistoryItem(
      matchKey: jsonInt(json['matchKey']),
      tourKey: jsonInt(json['tourKey']),
      tourName: jsonString(json['tourName']),
      modality: jsonString(json['modality']),
      stageKey: jsonInt(json['stageKey']),
      stageName: jsonString(json['stageName']),
      status: jsonString(json['status']),
      outcome: jsonString(json['outcome'], 'PENDING'),
      isBye: jsonBool(json['isBye']),
      isWalkover: jsonBool(json['isWalkover']),
      isRetired: jsonBool(json['isRetired']),
      matchDate: jsonNullableString(json['matchDate']),
      partner: partnerRaw != null
          ? PlayerMatchHistoryPerson.fromJson(partnerRaw)
          : null,
      opponents: jsonMapList(json['opponents'])
          .map(PlayerMatchHistoryPerson.fromJson)
          .toList(growable: false),
      opponentLabel: jsonString(json['opponentLabel']),
      scoreFormatted: jsonString(json['scoreFormatted']),
      setsFor: jsonInt(json['setsFor']),
      setsAgainst: jsonInt(json['setsAgainst']),
      gamesFor: jsonInt(json['gamesFor']),
      gamesAgainst: jsonInt(json['gamesAgainst']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'matchKey': matchKey,
        'tourKey': tourKey,
        'tourName': tourName,
        'modality': modality,
        'stageKey': stageKey,
        'stageName': stageName,
        'status': status,
        'outcome': outcome,
        'isBye': isBye,
        'isWalkover': isWalkover,
        'isRetired': isRetired,
        'matchDate': matchDate,
        'partner': partner?.toJson(),
        'opponents': opponents.map((o) => o.toJson()).toList(growable: false),
        'opponentLabel': opponentLabel,
        'scoreFormatted': scoreFormatted,
        'setsFor': setsFor,
        'setsAgainst': setsAgainst,
        'gamesFor': gamesFor,
        'gamesAgainst': gamesAgainst,
      };
}

final class PlayerMatchHistorySummary {
  const PlayerMatchHistorySummary({
    required this.total,
    required this.played,
    required this.won,
    required this.lost,
    required this.pending,
    required this.byes,
    required this.currentWinStreak,
    required this.bestWinStreak,
  });

  final int total;
  final int played;
  final int won;
  final int lost;
  final int pending;
  final int byes;
  final int currentWinStreak;
  final int bestWinStreak;

  factory PlayerMatchHistorySummary.fromJson(Map<String, Object?> json) {
    return PlayerMatchHistorySummary(
      total: jsonInt(json['total']),
      played: jsonInt(json['played']),
      won: jsonInt(json['won']),
      lost: jsonInt(json['lost']),
      pending: jsonInt(json['pending']),
      byes: jsonInt(json['byes']),
      currentWinStreak: jsonInt(json['currentWinStreak']),
      bestWinStreak: jsonInt(json['bestWinStreak']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'total': total,
        'played': played,
        'won': won,
        'lost': lost,
        'pending': pending,
        'byes': byes,
        'currentWinStreak': currentWinStreak,
        'bestWinStreak': bestWinStreak,
      };
}

final class PlayerMatchHistory {
  const PlayerMatchHistory({
    required this.profileKey,
    required this.summary,
    required this.matches,
  });

  final int profileKey;
  final PlayerMatchHistorySummary summary;
  final List<PlayerMatchHistoryItem> matches;

  factory PlayerMatchHistory.fromJson(Map<String, Object?> json) {
    final summaryRaw = jsonMap(json['summary']);
    return PlayerMatchHistory(
      profileKey: jsonInt(json['profileKey']),
      summary: summaryRaw != null
          ? PlayerMatchHistorySummary.fromJson(summaryRaw)
          : const PlayerMatchHistorySummary(
              total: 0,
              played: 0,
              won: 0,
              lost: 0,
              pending: 0,
              byes: 0,
              currentWinStreak: 0,
              bestWinStreak: 0,
            ),
      matches: jsonMapList(json['matches'])
          .map(PlayerMatchHistoryItem.fromJson)
          .toList(growable: false),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'profileKey': profileKey,
        'summary': summary.toJson(),
        'matches': matches.map((m) => m.toJson()).toList(growable: false),
      };
}
