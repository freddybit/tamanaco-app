import '../../../../core/network/json_parsers.dart';

/// Summary card returned by `GET /tournaments/portal/my` and `/portal/explore`.
final class PortalTournamentSummary {
  const PortalTournamentSummary({
    required this.tourKey,
    required this.tourName,
    this.tourDescription,
    required this.status,
    required this.modality,
    this.startDate,
    this.endDate,
    this.logoUrl,
    this.bannerUrl,
    this.sponsorImageUrl,
    this.primaryColor,
    this.secondaryColor,
    this.tertiaryColor,
    this.categoryName,
    required this.participantsCount,
    required this.isEnrolled,
    this.myParticipationKey,
    this.myLabel,
  });

  final int tourKey;
  final String tourName;
  final String? tourDescription;
  final String status;
  final String modality;
  final String? startDate;
  final String? endDate;
  final String? logoUrl;
  final String? bannerUrl;
  final String? sponsorImageUrl;
  final String? primaryColor;
  final String? secondaryColor;
  final String? tertiaryColor;
  final String? categoryName;
  final int participantsCount;
  final bool isEnrolled;
  final int? myParticipationKey;
  final String? myLabel;

  factory PortalTournamentSummary.fromJson(Map<String, Object?> json) {
    return PortalTournamentSummary(
      tourKey: jsonInt(json['tourKey']),
      tourName: jsonString(json['tourName']),
      tourDescription: jsonNullableString(json['tourDescription']),
      status: jsonString(json['status']),
      modality: jsonString(json['modality']),
      startDate: jsonNullableString(json['startDate']),
      endDate: jsonNullableString(json['endDate']),
      logoUrl: jsonNullableString(json['logoUrl']) ??
          jsonNullableString(json['logo']),
      bannerUrl: jsonNullableString(json['bannerUrl']) ??
          jsonNullableString(json['banner']),
      sponsorImageUrl: jsonNullableString(json['sponsorImageUrl']) ??
          jsonNullableString(json['sponsorImage']),
      primaryColor: jsonNullableString(json['primaryColor']),
      secondaryColor: jsonNullableString(json['secondaryColor']),
      tertiaryColor: jsonNullableString(json['tertiaryColor']),
      categoryName: jsonNullableString(json['categoryName']),
      participantsCount: jsonInt(json['participantsCount']),
      isEnrolled: jsonBool(json['isEnrolled']),
      myParticipationKey: jsonNullableInt(json['myParticipationKey']),
      myLabel: jsonNullableString(json['myLabel']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'tourKey': tourKey,
        'tourName': tourName,
        'tourDescription': tourDescription,
        'status': status,
        'modality': modality,
        'startDate': startDate,
        'endDate': endDate,
        'logoUrl': logoUrl,
        'bannerUrl': bannerUrl,
        'sponsorImageUrl': sponsorImageUrl,
        'primaryColor': primaryColor,
        'secondaryColor': secondaryColor,
        'tertiaryColor': tertiaryColor,
        'categoryName': categoryName,
        'participantsCount': participantsCount,
        'isEnrolled': isEnrolled,
        'myParticipationKey': myParticipationKey,
        'myLabel': myLabel,
      };
}

final class PortalParticipantPlayer {
  const PortalParticipantPlayer({
    required this.profileKey,
    required this.fullName,
    this.photoUrl,
  });

  final int profileKey;
  final String fullName;
  final String? photoUrl;

  factory PortalParticipantPlayer.fromJson(Map<String, Object?> json) {
    return PortalParticipantPlayer(
      profileKey: jsonInt(json['profileKey']),
      fullName: jsonString(json['fullName']),
      photoUrl: jsonNullableString(json['photoUrl']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'profileKey': profileKey,
        'fullName': fullName,
        'photoUrl': photoUrl,
      };
}

final class PortalParticipant {
  const PortalParticipant({
    required this.partKey,
    required this.label,
    this.players = const <PortalParticipantPlayer>[],
  });

  final int partKey;
  final String label;
  final List<PortalParticipantPlayer> players;

  factory PortalParticipant.fromJson(Map<String, Object?> json) {
    return PortalParticipant(
      partKey: jsonInt(json['partKey']),
      label: jsonString(json['label']),
      players: jsonMapList(json['players'])
          .map(PortalParticipantPlayer.fromJson)
          .toList(growable: false),
    );
  }
}

final class PortalStandingRow {
  const PortalStandingRow({
    this.participationKey,
    required this.position,
    required this.label,
    required this.played,
    required this.won,
    required this.lost,
    required this.points,
    required this.gamesDiff,
  });

  final int? participationKey;
  final int position;
  final String label;
  final int played;
  final int won;
  final int lost;
  final int points;
  final int gamesDiff;

  factory PortalStandingRow.fromJson(Map<String, Object?> json, int fallbackPos) {
    final rawLabel = json['label'] ??
        json['participantLabel'] ??
        json['name'] ??
        'Participante';
    return PortalStandingRow(
      participationKey: jsonNullableInt(
        json['participationKey'] ?? json['partKey'],
      ),
      position: jsonInt(json['position'] ?? json['rank'], fallbackPos),
      label: jsonString(rawLabel, 'Participante'),
      played: jsonInt(json['played'] ?? json['matchesPlayed']),
      won: jsonInt(json['won'] ?? json['wins'] ?? json['matchesWon']),
      lost: jsonInt(json['lost'] ?? json['losses'] ?? json['matchesLost']),
      points: jsonInt(json['points'] ?? json['pts']),
      gamesDiff: jsonInt(json['gamesDiff'] ?? json['gameDiff']),
    );
  }
}

final class PortalStageSummary {
  const PortalStageSummary({
    required this.stageKey,
    required this.stageName,
    required this.format,
    required this.matches,
  });

  final int stageKey;
  final String stageName;
  final String format;
  final List<PortalStageMatch> matches;

  factory PortalStageSummary.fromJson(Map<String, Object?> json) {
    return PortalStageSummary(
      stageKey: jsonInt(json['tournamentStageKey']),
      stageName: jsonString(json['stageName']),
      format: jsonString(json['format']),
      matches: jsonMapList(json['matches'])
          .map(PortalStageMatch.fromJson)
          .toList(growable: false),
    );
  }
}

final class PortalStageMatch {
  const PortalStageMatch({
    required this.matchKey,
    required this.roundNumber,
    required this.status,
    required this.sideALabel,
    required this.sideBLabel,
    this.scoreLabel,
    this.stageName,
    this.scheduledAt,
    this.pitchName,
  });

  final int matchKey;
  final int roundNumber;
  final String status;
  final String sideALabel;
  final String sideBLabel;
  final String? scoreLabel;
  final String? stageName;
  final String? scheduledAt;
  final String? pitchName;

  factory PortalStageMatch.fromJson(Map<String, Object?> json) {
    final slots = jsonMapList(json['slots']);
    String a = 'Por definir';
    String b = 'Por definir';
    if (slots.isNotEmpty) {
      a = jsonString(slots[0]['label'] ?? slots[0]['participationLabel'], a);
    }
    if (slots.length > 1) {
      b = jsonString(slots[1]['label'] ?? slots[1]['participationLabel'], b);
    } else if (json['opponentLabel'] is String) {
      a = 'Tú';
      b = jsonString(json['opponentLabel'], b);
    }

    var score = jsonNullableString(json['scoreFormatted'] ?? json['scoreLabel']);
    if (score == null) {
      final formatted = formatSetScoreList(json['sets']);
      if (formatted.isNotEmpty) score = formatted;
    }

    return PortalStageMatch(
      matchKey: jsonInt(json['matchKey']),
      roundNumber: jsonInt(json['roundNumber'], 1),
      status: jsonString(json['status'], 'PENDIENTE'),
      sideALabel: a,
      sideBLabel: b,
      scoreLabel: score,
      stageName: jsonNullableString(json['stageName']),
      scheduledAt: jsonNullableString(json['scheduledAt']),
      pitchName: jsonNullableString(json['pitchName']),
    );
  }
}

/// Authoritative detail payload returned by `GET /tournaments/portal/:tourKey`.
final class PortalTournamentDetail {
  const PortalTournamentDetail({
    required this.tournament,
    required this.isEnrolled,
    this.myParticipationKey,
    required this.participations,
    required this.stages,
    required this.globalStandings,
    required this.myMatches,
    required this.rawJson,
  });

  final PortalTournamentSummary tournament;
  final bool isEnrolled;
  final int? myParticipationKey;
  final List<PortalParticipant> participations;
  final List<PortalStageSummary> stages;
  final List<PortalStandingRow> globalStandings;
  final List<PortalStageMatch> myMatches;
  final Map<String, Object?> rawJson;

  factory PortalTournamentDetail.fromJson(Map<String, Object?> json) {
    final tourRaw = jsonMap(json['tournament']);
    final graphRaw = jsonMap(json['graph']);
    final globalRaw = json['globalStandings'];
    final globalMap = jsonMap(globalRaw);
    final standingsRows = globalMap != null
        ? jsonMapList(globalMap['standings'] ?? globalMap['rows'])
        : jsonMapList(globalRaw);

    return PortalTournamentDetail(
      tournament: tourRaw != null
          ? PortalTournamentSummary.fromJson(tourRaw)
          : const PortalTournamentSummary(
              tourKey: 0,
              tourName: 'Torneo',
              status: '',
              modality: '',
              participantsCount: 0,
              isEnrolled: false,
            ),
      isEnrolled: jsonBool(json['isEnrolled']),
      myParticipationKey: jsonNullableInt(json['myParticipationKey']),
      participations: jsonMapList(json['participations'])
          .map(PortalParticipant.fromJson)
          .toList(growable: false),
      stages: jsonMapList(graphRaw?['stages'])
          .map(PortalStageSummary.fromJson)
          .toList(growable: false),
      globalStandings: standingsRows
          .asMap()
          .entries
          .map((e) => PortalStandingRow.fromJson(e.value, e.key + 1))
          .toList(growable: false),
      myMatches: jsonMapList(json['myMatches'])
          .map(PortalStageMatch.fromJson)
          .toList(growable: false),
      rawJson: json,
    );
  }
}

/// Per-participant tournament stats matching
/// `GET /tournaments/portal/:tourKey/participants/:parKey/stats`.
final class ParticipantStatsPlayer {
  const ParticipantStatsPlayer({
    required this.profileKey,
    required this.fullName,
    this.rankingPosition,
  });

  final int profileKey;
  final String fullName;
  final int? rankingPosition;

  factory ParticipantStatsPlayer.fromJson(Map<String, Object?> json) {
    return ParticipantStatsPlayer(
      profileKey: jsonInt(json['profileKey']),
      fullName: jsonString(json['fullName']),
      rankingPosition: jsonNullableInt(json['rankingPosition']),
    );
  }
}

final class ParticipantStatsTotals {
  const ParticipantStatsTotals({
    required this.played,
    required this.won,
    required this.lost,
    required this.winPct,
    required this.setsPlayed,
    required this.setsWon,
    required this.setsLost,
    required this.setsDiff,
    required this.setsWinPct,
    required this.gamesPlayed,
    required this.gamesWon,
    required this.gamesLost,
    required this.gamesDiff,
    required this.gamesWinPct,
    required this.walkoverWins,
    required this.walkoverLosses,
    required this.retiredWins,
    required this.retiredLosses,
    required this.tiebreaksWon,
    required this.tiebreaksLost,
    required this.superTiebreaksWon,
    required this.superTiebreaksLost,
    required this.avgGamesWonPerMatch,
    required this.avgGamesLostPerMatch,
    required this.byes,
    required this.pending,
  });

  final int played;
  final int won;
  final int lost;
  final double winPct;
  final int setsPlayed;
  final int setsWon;
  final int setsLost;
  final int setsDiff;
  final double setsWinPct;
  final int gamesPlayed;
  final int gamesWon;
  final int gamesLost;
  final int gamesDiff;
  final double gamesWinPct;
  final int walkoverWins;
  final int walkoverLosses;
  final int retiredWins;
  final int retiredLosses;
  final int tiebreaksWon;
  final int tiebreaksLost;
  final int superTiebreaksWon;
  final int superTiebreaksLost;
  final double avgGamesWonPerMatch;
  final double avgGamesLostPerMatch;
  final int byes;
  final int pending;

  factory ParticipantStatsTotals.fromJson(Map<String, Object?> json) {
    return ParticipantStatsTotals(
      played: jsonInt(json['played']),
      won: jsonInt(json['won']),
      lost: jsonInt(json['lost']),
      winPct: jsonDouble(json['winPct']),
      setsPlayed: jsonInt(json['setsPlayed']),
      setsWon: jsonInt(json['setsWon']),
      setsLost: jsonInt(json['setsLost']),
      setsDiff: jsonInt(json['setsDiff']),
      setsWinPct: jsonDouble(json['setsWinPct']),
      gamesPlayed: jsonInt(json['gamesPlayed']),
      gamesWon: jsonInt(json['gamesWon']),
      gamesLost: jsonInt(json['gamesLost']),
      gamesDiff: jsonInt(json['gamesDiff']),
      gamesWinPct: jsonDouble(json['gamesWinPct']),
      walkoverWins: jsonInt(json['walkoverWins']),
      walkoverLosses: jsonInt(json['walkoverLosses']),
      retiredWins: jsonInt(json['retiredWins']),
      retiredLosses: jsonInt(json['retiredLosses']),
      tiebreaksWon: jsonInt(json['tiebreaksWon']),
      tiebreaksLost: jsonInt(json['tiebreaksLost']),
      superTiebreaksWon: jsonInt(json['superTiebreaksWon']),
      superTiebreaksLost: jsonInt(json['superTiebreaksLost']),
      avgGamesWonPerMatch: jsonDouble(json['avgGamesWonPerMatch']),
      avgGamesLostPerMatch: jsonDouble(json['avgGamesLostPerMatch']),
      byes: jsonInt(json['byes']),
      pending: jsonInt(json['pending']),
    );
  }
}

final class ParticipantStageStats {
  const ParticipantStageStats({
    required this.stageKey,
    required this.stageName,
    required this.format,
    required this.played,
    required this.won,
    required this.lost,
    required this.winPct,
    required this.setsPlayed,
    required this.setsWon,
    required this.setsLost,
    required this.setsWinPct,
    required this.gamesPlayed,
    required this.gamesWon,
    required this.gamesLost,
    required this.gamesWinPct,
  });

  final int stageKey;
  final String stageName;
  final String format;
  final int played;
  final int won;
  final int lost;
  final double winPct;
  final int setsPlayed;
  final int setsWon;
  final int setsLost;
  final double setsWinPct;
  final int gamesPlayed;
  final int gamesWon;
  final int gamesLost;
  final double gamesWinPct;

  factory ParticipantStageStats.fromJson(Map<String, Object?> json) {
    return ParticipantStageStats(
      stageKey: jsonInt(json['stageKey']),
      stageName: jsonString(json['stageName']),
      format: jsonString(json['format']),
      played: jsonInt(json['played']),
      won: jsonInt(json['won']),
      lost: jsonInt(json['lost']),
      winPct: jsonDouble(json['winPct']),
      setsPlayed: jsonInt(json['setsPlayed']),
      setsWon: jsonInt(json['setsWon']),
      setsLost: jsonInt(json['setsLost']),
      setsWinPct: jsonDouble(json['setsWinPct']),
      gamesPlayed: jsonInt(json['gamesPlayed']),
      gamesWon: jsonInt(json['gamesWon']),
      gamesLost: jsonInt(json['gamesLost']),
      gamesWinPct: jsonDouble(json['gamesWinPct']),
    );
  }
}

final class ParticipantMatchStatsItem {
  const ParticipantMatchStatsItem({
    required this.matchKey,
    required this.stageName,
    this.parentStageName,
    required this.roundNumber,
    required this.opponentLabel,
    required this.outcome,
    required this.scoreFormatted,
    required this.setsFor,
    required this.setsAgainst,
    required this.gamesFor,
    required this.gamesAgainst,
    required this.isBye,
  });

  final int matchKey;
  final String stageName;
  final String? parentStageName;
  final int roundNumber;
  final String opponentLabel;
  final String outcome;
  final String scoreFormatted;
  final int setsFor;
  final int setsAgainst;
  final int gamesFor;
  final int gamesAgainst;
  final bool isBye;

  factory ParticipantMatchStatsItem.fromJson(Map<String, Object?> json) {
    return ParticipantMatchStatsItem(
      matchKey: jsonInt(json['matchKey']),
      stageName: jsonString(json['stageName']),
      parentStageName: jsonNullableString(json['parentStageName']),
      roundNumber: jsonInt(json['roundNumber'], 1),
      opponentLabel: jsonString(json['opponentLabel'], 'Por definir'),
      outcome: jsonString(json['outcome'], 'PENDING'),
      scoreFormatted: jsonString(json['scoreFormatted']),
      setsFor: jsonInt(json['setsFor']),
      setsAgainst: jsonInt(json['setsAgainst']),
      gamesFor: jsonInt(json['gamesFor']),
      gamesAgainst: jsonInt(json['gamesAgainst']),
      isBye: jsonBool(json['isBye']),
    );
  }
}

final class ParticipantTournamentStats {
  const ParticipantTournamentStats({
    required this.tourKey,
    required this.tourName,
    required this.modality,
    this.categoryName,
    required this.participationKey,
    required this.label,
    required this.players,
    required this.totals,
    required this.stages,
    required this.matches,
    required this.rawJson,
  });

  final int tourKey;
  final String tourName;
  final String modality;
  final String? categoryName;
  final int participationKey;
  final String label;
  final List<ParticipantStatsPlayer> players;
  final ParticipantStatsTotals totals;
  final List<ParticipantStageStats> stages;
  final List<ParticipantMatchStatsItem> matches;
  final Map<String, Object?> rawJson;

  factory ParticipantTournamentStats.fromJson(Map<String, Object?> json) {
    return ParticipantTournamentStats(
      tourKey: jsonInt(json['tourKey']),
      tourName: jsonString(json['tourName']),
      modality: jsonString(json['modality']),
      categoryName: jsonNullableString(json['categoryName']),
      participationKey: jsonInt(json['participationKey']),
      label: jsonString(json['label']),
      players: jsonMapList(json['players'])
          .map(ParticipantStatsPlayer.fromJson)
          .toList(growable: false),
      totals: ParticipantStatsTotals.fromJson(
        jsonMap(json['totals']) ?? const <String, Object?>{},
      ),
      stages: jsonMapList(json['stages'])
          .map(ParticipantStageStats.fromJson)
          .toList(growable: false),
      matches: jsonMapList(json['matches'])
          .map(ParticipantMatchStatsItem.fromJson)
          .toList(growable: false),
      rawJson: json,
    );
  }
}
