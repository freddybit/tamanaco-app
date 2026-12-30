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
      tourKey: (json['tourKey'] as num?)?.toInt() ?? 0,
      tourName: (json['tourName'] as String?) ?? '',
      tourDescription: json['tourDescription'] as String?,
      status: (json['status'] as String?) ?? '',
      modality: (json['modality'] as String?) ?? '',
      startDate: json['startDate']?.toString(),
      endDate: json['endDate']?.toString(),
      logoUrl: json['logoUrl'] as String?,
      bannerUrl: json['bannerUrl'] as String?,
      primaryColor: json['primaryColor'] as String?,
      secondaryColor: json['secondaryColor'] as String?,
      tertiaryColor: json['tertiaryColor'] as String?,
      categoryName: json['categoryName'] as String?,
      participantsCount: (json['participantsCount'] as num?)?.toInt() ?? 0,
      isEnrolled: (json['isEnrolled'] as bool?) ?? false,
      myParticipationKey: (json['myParticipationKey'] as num?)?.toInt(),
      myLabel: json['myLabel'] as String?,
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

final class PortalParticipant {
  const PortalParticipant({required this.partKey, required this.label});

  final int partKey;
  final String label;

  factory PortalParticipant.fromJson(Map<String, Object?> json) {
    return PortalParticipant(
      partKey: (json['partKey'] as num?)?.toInt() ?? 0,
      label: (json['label'] as String?) ?? '',
    );
  }
}

final class PortalStandingRow {
  const PortalStandingRow({
    required this.position,
    required this.label,
    required this.played,
    required this.won,
    required this.lost,
    required this.points,
    required this.gamesDiff,
  });

  final int position;
  final String label;
  final int played;
  final int won;
  final int lost;
  final int points;
  final int gamesDiff;

  factory PortalStandingRow.fromJson(Map<String, Object?> json, int fallbackPos) {
    int readInt(List<String> keys, [int fallback = 0]) {
      for (final k in keys) {
        final v = json[k];
        if (v is num) return v.toInt();
      }
      return fallback;
    }

    final rawLabel = json['label'] ??
        json['participantLabel'] ??
        json['name'] ??
        'Participante';
    return PortalStandingRow(
      position: readInt(const <String>['position', 'rank'], fallbackPos),
      label: rawLabel.toString(),
      played: readInt(const <String>['played', 'matchesPlayed']),
      won: readInt(const <String>['won', 'wins', 'matchesWon']),
      lost: readInt(const <String>['lost', 'losses', 'matchesLost']),
      points: readInt(const <String>['points', 'pts']),
      gamesDiff: readInt(const <String>['gamesDiff', 'gameDiff']),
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
    final matchesRaw = json['matches'];
    return PortalStageSummary(
      stageKey: (json['tournamentStageKey'] as num?)?.toInt() ?? 0,
      stageName: (json['stageName'] as String?) ?? '',
      format: (json['format'] as String?) ?? '',
      matches: matchesRaw is List<Object?>
          ? matchesRaw
              .whereType<Map<String, Object?>>()
              .map(PortalStageMatch.fromJson)
              .toList(growable: false)
          : const <PortalStageMatch>[],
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
  });

  final int matchKey;
  final int roundNumber;
  final String status;
  final String sideALabel;
  final String sideBLabel;
  final String? scoreLabel;
  final String? stageName;

  factory PortalStageMatch.fromJson(Map<String, Object?> json) {
    final slotsRaw = json['slots'];
    String a = 'Por definir';
    String b = 'Por definir';
    if (slotsRaw is List<Object?>) {
      final slots = slotsRaw.whereType<Map<String, Object?>>().toList();
      if (slots.isNotEmpty) {
        a = (slots[0]['label'] ?? slots[0]['participationLabel'] ?? a).toString();
      }
      if (slots.length > 1) {
        b = (slots[1]['label'] ?? slots[1]['participationLabel'] ?? b).toString();
      }
    } else if (json['opponentLabel'] is String) {
      a = 'Tú';
      b = json['opponentLabel'] as String;
    }

    final score = json['scoreFormatted'] ?? json['scoreLabel'];
    return PortalStageMatch(
      matchKey: (json['matchKey'] as num?)?.toInt() ?? 0,
      roundNumber: (json['roundNumber'] as num?)?.toInt() ?? 1,
      status: (json['status'] as String?) ?? 'PENDIENTE',
      sideALabel: a,
      sideBLabel: b,
      scoreLabel: score is String && score.trim().isNotEmpty ? score.trim() : null,
      stageName: json['stageName'] as String?,
    );
  }
}

/// Authoritative detail payload returned by `GET /tournaments/portal/:tourKey`.
final class PortalTournamentDetail {
  const PortalTournamentDetail({
    required this.tournament,
    required this.isEnrolled,
    required this.participations,
    required this.stages,
    required this.globalStandings,
    required this.myMatches,
    required this.rawJson,
  });

  final PortalTournamentSummary tournament;
  final bool isEnrolled;
  final List<PortalParticipant> participations;
  final List<PortalStageSummary> stages;
  final List<PortalStandingRow> globalStandings;
  final List<PortalStageMatch> myMatches;
  final Map<String, Object?> rawJson;

  factory PortalTournamentDetail.fromJson(Map<String, Object?> json) {
    final tourRaw = json['tournament'];
    final partsRaw = json['participations'];
    final graphRaw = json['graph'];
    final stagesRaw =
        graphRaw is Map<String, Object?> ? graphRaw['stages'] : null;
    final globalRaw = json['globalStandings'];
    final standingsRowsRaw = globalRaw is Map<String, Object?>
        ? (globalRaw['standings'] ?? globalRaw['rows'])
        : globalRaw;
    final myMatchesRaw = json['myMatches'];

    return PortalTournamentDetail(
      tournament: tourRaw is Map<String, Object?>
          ? PortalTournamentSummary.fromJson(tourRaw)
          : const PortalTournamentSummary(
              tourKey: 0,
              tourName: 'Torneo',
              status: '',
              modality: '',
              participantsCount: 0,
              isEnrolled: false,
            ),
      isEnrolled: (json['isEnrolled'] as bool?) ?? false,
      participations: partsRaw is List<Object?>
          ? partsRaw
              .whereType<Map<String, Object?>>()
              .map(PortalParticipant.fromJson)
              .toList(growable: false)
          : const <PortalParticipant>[],
      stages: stagesRaw is List<Object?>
          ? stagesRaw
              .whereType<Map<String, Object?>>()
              .map(PortalStageSummary.fromJson)
              .toList(growable: false)
          : const <PortalStageSummary>[],
      globalStandings: standingsRowsRaw is List<Object?>
          ? standingsRowsRaw
              .whereType<Map<String, Object?>>()
              .toList()
              .asMap()
              .entries
              .map((e) => PortalStandingRow.fromJson(e.value, e.key + 1))
              .toList(growable: false)
          : const <PortalStandingRow>[],
      myMatches: myMatchesRaw is List<Object?>
          ? myMatchesRaw
              .whereType<Map<String, Object?>>()
              .map(PortalStageMatch.fromJson)
              .toList(growable: false)
          : const <PortalStageMatch>[],
      rawJson: json,
    );
  }
}
