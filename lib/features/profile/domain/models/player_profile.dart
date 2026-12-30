/// Unified stats attached to `GET /players/me`.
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
    int readInt(String key) => (json[key] as num?)?.toInt() ?? 0;
    return PlayerStats(
      matchesPlayed: readInt('matchesPlayed'),
      matchesWon: readInt('matchesWon'),
      matchesLost: readInt('matchesLost'),
      winStreak: readInt('winStreak'),
      bestWinStreak: readInt('bestWinStreak'),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'matchesPlayed': matchesPlayed,
        'matchesWon': matchesWon,
        'matchesLost': matchesLost,
        'winStreak': winStreak,
        'bestWinStreak': bestWinStreak,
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
    this.photoOneUrl,
    this.placeName,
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
  final String? photoOneUrl;
  final String? placeName;
  final bool isActive;
  final PlayerStats? stats;

  String get fullName => <String?>[
        firstName,
        secondName,
        firstLastname,
        secondLastname,
      ].whereType<String>().map((s) => s.trim()).where((s) => s.isNotEmpty).join(' ');

  factory PlayerProfile.fromJson(Map<String, Object?> json) {
    final statsRaw = json['stats'];
    final placeRaw = json['place'];
    String? placeName;
    if (placeRaw is Map<String, Object?>) {
      final name = placeRaw['name'] ?? placeRaw['placeName'];
      if (name is String && name.trim().isNotEmpty) {
        placeName = name.trim();
      }
    }

    return PlayerProfile(
      profileKey: (json['profileKey'] as num?)?.toInt() ?? 0,
      firstName: (json['firstName'] as String?) ?? '',
      secondName: json['secondName'] as String?,
      firstLastname: (json['firstLastname'] as String?) ?? '',
      secondLastname: json['secondLastname'] as String?,
      birthday: json['birthday']?.toString(),
      sex: (json['sex'] as String?) ?? '',
      photoOneUrl: json['photoOneUrl'] as String?,
      placeName: placeName,
      isActive: (json['isActive'] as bool?) ?? true,
      stats: statsRaw is Map<String, Object?> ? PlayerStats.fromJson(statsRaw) : null,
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
        'photoOneUrl': photoOneUrl,
        if (placeName != null) 'place': <String, Object?>{'name': placeName},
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
      profileKey: (json['profileKey'] as num?)?.toInt() ?? 0,
      fullName: (json['fullName'] as String?) ?? '',
      isActive: (json['isActive'] as bool?) ?? true,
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
    final partnerRaw = json['partner'];
    final opponentsRaw = json['opponents'];

    return PlayerMatchHistoryItem(
      matchKey: (json['matchKey'] as num?)?.toInt() ?? 0,
      tourKey: (json['tourKey'] as num?)?.toInt() ?? 0,
      tourName: (json['tourName'] as String?) ?? '',
      modality: (json['modality'] as String?) ?? '',
      stageKey: (json['stageKey'] as num?)?.toInt() ?? 0,
      stageName: (json['stageName'] as String?) ?? '',
      status: (json['status'] as String?) ?? '',
      outcome: (json['outcome'] as String?) ?? 'PENDING',
      isBye: (json['isBye'] as bool?) ?? false,
      isWalkover: (json['isWalkover'] as bool?) ?? false,
      isRetired: (json['isRetired'] as bool?) ?? false,
      matchDate: json['matchDate'] as String?,
      partner: partnerRaw is Map<String, Object?>
          ? PlayerMatchHistoryPerson.fromJson(partnerRaw)
          : null,
      opponents: opponentsRaw is List<Object?>
          ? opponentsRaw
              .whereType<Map<String, Object?>>()
              .map(PlayerMatchHistoryPerson.fromJson)
              .toList(growable: false)
          : const <PlayerMatchHistoryPerson>[],
      opponentLabel: (json['opponentLabel'] as String?) ?? '',
      scoreFormatted: (json['scoreFormatted'] as String?) ?? '',
      setsFor: (json['setsFor'] as num?)?.toInt() ?? 0,
      setsAgainst: (json['setsAgainst'] as num?)?.toInt() ?? 0,
      gamesFor: (json['gamesFor'] as num?)?.toInt() ?? 0,
      gamesAgainst: (json['gamesAgainst'] as num?)?.toInt() ?? 0,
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
    int readInt(String key) => (json[key] as num?)?.toInt() ?? 0;
    return PlayerMatchHistorySummary(
      total: readInt('total'),
      played: readInt('played'),
      won: readInt('won'),
      lost: readInt('lost'),
      pending: readInt('pending'),
      byes: readInt('byes'),
      currentWinStreak: readInt('currentWinStreak'),
      bestWinStreak: readInt('bestWinStreak'),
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
    final summaryRaw = json['summary'];
    final matchesRaw = json['matches'];
    return PlayerMatchHistory(
      profileKey: (json['profileKey'] as num?)?.toInt() ?? 0,
      summary: summaryRaw is Map<String, Object?>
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
      matches: matchesRaw is List<Object?>
          ? matchesRaw
              .whereType<Map<String, Object?>>()
              .map(PlayerMatchHistoryItem.fromJson)
              .toList(growable: false)
          : const <PlayerMatchHistoryItem>[],
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'profileKey': profileKey,
        'summary': summary.toJson(),
        'matches': matches.map((m) => m.toJson()).toList(growable: false),
      };
}
