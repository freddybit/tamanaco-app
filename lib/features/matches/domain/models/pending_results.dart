import '../../../../core/network/json_parsers.dart';

/// Matches backend `SetScoreInputDto` (`api-tamanaco/src/tournaments/dto/match-result.dto.ts`).
final class SetScoreInput {
  const SetScoreInput({
    required this.setNumber,
    required this.gamesPlayerOne,
    required this.gamesPlayerTwo,
    this.tieBreak,
    this.tiePlayerOne,
    this.tiePlayerTwo,
    this.superTieBreak,
  });

  final int setNumber;
  final int gamesPlayerOne;
  final int gamesPlayerTwo;
  final bool? tieBreak;
  final int? tiePlayerOne;
  final int? tiePlayerTwo;
  final bool? superTieBreak;

  factory SetScoreInput.fromJson(Map<String, Object?> json) {
    return SetScoreInput(
      setNumber: jsonInt(json['setNumber'], 1),
      gamesPlayerOne: jsonInt(json['gamesPlayerOne']),
      gamesPlayerTwo: jsonInt(json['gamesPlayerTwo']),
      tieBreak: json['tieBreak'] is bool ? json['tieBreak'] as bool : null,
      tiePlayerOne: jsonNullableInt(json['tiePlayerOne']),
      tiePlayerTwo: jsonNullableInt(json['tiePlayerTwo']),
      superTieBreak:
          json['superTieBreak'] is bool ? json['superTieBreak'] as bool : null,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'setNumber': setNumber,
        'gamesPlayerOne': gamesPlayerOne,
        'gamesPlayerTwo': gamesPlayerTwo,
        if (tieBreak != null) 'tieBreak': tieBreak,
        if (tiePlayerOne != null) 'tiePlayerOne': tiePlayerOne,
        if (tiePlayerTwo != null) 'tiePlayerTwo': tiePlayerTwo,
        if (superTieBreak != null) 'superTieBreak': superTieBreak,
      };
}

final class MatchProposalSummary {
  const MatchProposalSummary({
    required this.proposalKey,
    required this.status,
    required this.proposerSlot,
    this.proposedStatus,
    this.winnerSlot,
    this.scoreFormatted,
    this.disputeReason,
    this.proposedByName,
    this.proposedSets = const <SetScoreInput>[],
  });

  final int proposalKey;
  final String status;
  final int proposerSlot;
  final String? proposedStatus;
  final int? winnerSlot;
  final String? scoreFormatted;
  final String? disputeReason;
  final String? proposedByName;
  final List<SetScoreInput> proposedSets;

  factory MatchProposalSummary.fromJson(Map<String, Object?> json) {
    final resultRaw = jsonMap(json['proposedResult']);
    var proposedStatus = jsonNullableString(json['proposedStatus']);
    var winnerSlot =
        jsonNullableInt(json['proposedWinnerSlot'] ?? json['winnerSlot']);
    final rawSetsList = jsonMapList(json['proposedSets'] ?? resultRaw?['sets']);
    final parsedSets =
        rawSetsList.map(SetScoreInput.fromJson).toList(growable: false);

    String? score;
    if (resultRaw != null) {
      proposedStatus ??= jsonNullableString(resultRaw['status']);
      winnerSlot ??= jsonNullableInt(resultRaw['winnerSlot']);
      score = jsonNullableString(resultRaw['scoreFormatted']);
    }

    score ??= jsonNullableString(json['scoreFormatted']);
    if (score == null) {
      final setsText = formatSetScoreList(
        json['proposedSets'] ?? resultRaw?['sets'],
      );
      if (setsText.isNotEmpty) {
        score = setsText;
      } else if (proposedStatus == 'WALKOVER') {
        score = 'W.O.';
      } else if (proposedStatus == 'RETIRED') {
        score = 'Retiro';
      }
    }

    return MatchProposalSummary(
      proposalKey: jsonInt(json['proposalKey']),
      status: jsonString(json['status'], 'PENDING'),
      proposerSlot: jsonInt(json['proposerSlot'], 1),
      proposedStatus: proposedStatus,
      winnerSlot: winnerSlot,
      scoreFormatted: score,
      disputeReason: jsonNullableString(json['disputeReason']),
      proposedByName: jsonNullableString(json['proposedByName']),
      proposedSets: parsedSets,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'proposalKey': proposalKey,
        'status': status,
        'proposerSlot': proposerSlot,
        'proposedStatus': proposedStatus,
        'winnerSlot': winnerSlot,
        'scoreFormatted': scoreFormatted,
        'disputeReason': disputeReason,
        'proposedByName': proposedByName,
        'proposedSets':
            proposedSets.map((s) => s.toJson()).toList(growable: false),
      };
}

final class PendingResultItem {
  const PendingResultItem({
    required this.tourKey,
    required this.tourName,
    required this.modality,
    required this.stageName,
    required this.roundNumber,
    required this.matchKey,
    required this.matchStatus,
    required this.mySlot,
    required this.slot1Label,
    required this.slot2Label,
    required this.proposal,
  });

  final int tourKey;
  final String tourName;
  final String modality;
  final String stageName;
  final int roundNumber;
  final int matchKey;
  final String matchStatus;
  final int mySlot;
  final String slot1Label;
  final String slot2Label;
  final MatchProposalSummary proposal;

  factory PendingResultItem.fromJson(Map<String, Object?> json) {
    final proposalRaw = jsonMap(json['proposal']);
    return PendingResultItem(
      tourKey: jsonInt(json['tourKey']),
      tourName: jsonString(json['tourName'], 'Torneo'),
      modality: jsonString(json['modality'], 'SINGLES'),
      stageName: jsonString(json['stageName'], 'Fase'),
      roundNumber: jsonInt(json['roundNumber'], 1),
      matchKey: jsonInt(json['matchKey']),
      matchStatus: jsonString(json['matchStatus']),
      mySlot: jsonInt(json['mySlot'], 1),
      slot1Label: jsonString(json['slot1Label'], 'Jugador 1'),
      slot2Label: jsonString(json['slot2Label'], 'Jugador 2'),
      proposal: proposalRaw != null
          ? MatchProposalSummary.fromJson(proposalRaw)
          : const MatchProposalSummary(
              proposalKey: 0,
              status: 'PENDING',
              proposerSlot: 1,
            ),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'tourKey': tourKey,
        'tourName': tourName,
        'modality': modality,
        'stageName': stageName,
        'roundNumber': roundNumber,
        'matchKey': matchKey,
        'matchStatus': matchStatus,
        'mySlot': mySlot,
        'slot1Label': slot1Label,
        'slot2Label': slot2Label,
        'proposal': proposal.toJson(),
      };
}

final class PendingResultsPayload {
  const PendingResultsPayload({
    required this.awaitingMyConfirmation,
    required this.submittedByMe,
    required this.disputed,
    required this.totalActionable,
  });

  const PendingResultsPayload.empty()
      : awaitingMyConfirmation = const <PendingResultItem>[],
        submittedByMe = const <PendingResultItem>[],
        disputed = const <PendingResultItem>[],
        totalActionable = 0;

  final List<PendingResultItem> awaitingMyConfirmation;
  final List<PendingResultItem> submittedByMe;
  final List<PendingResultItem> disputed;
  final int totalActionable;

  bool get isEmpty =>
      awaitingMyConfirmation.isEmpty && submittedByMe.isEmpty && disputed.isEmpty;

  Set<int> get allMatchKeys => <int>{
        for (final item in awaitingMyConfirmation) item.matchKey,
        for (final item in submittedByMe) item.matchKey,
        for (final item in disputed) item.matchKey,
      };

  factory PendingResultsPayload.fromJson(Map<String, Object?> json) {
    final awaiting = jsonMapList(json['awaitingMyConfirmation'])
        .map(PendingResultItem.fromJson)
        .toList(growable: false);
    final submitted = jsonMapList(json['submittedByMe'])
        .map(PendingResultItem.fromJson)
        .toList(growable: false);
    final disputed = jsonMapList(json['disputed'])
        .map(PendingResultItem.fromJson)
        .toList(growable: false);
    return PendingResultsPayload(
      awaitingMyConfirmation: awaiting,
      submittedByMe: submitted,
      disputed: disputed,
      totalActionable: jsonInt(json['totalActionable'], awaiting.length),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'awaitingMyConfirmation':
            awaitingMyConfirmation.map((e) => e.toJson()).toList(growable: false),
        'submittedByMe':
            submittedByMe.map((e) => e.toJson()).toList(growable: false),
        'disputed': disputed.map((e) => e.toJson()).toList(growable: false),
        'totalActionable': totalActionable,
      };
}

/// Aggregated tournament filter option shown as a chip in **Por jugar**.
final class UpcomingTournamentFilter {
  const UpcomingTournamentFilter({
    required this.tourKey,
    required this.tourName,
    required this.matchCount,
    this.primaryColor,
  });

  final int tourKey;
  final String tourName;
  final int matchCount;
  final String? primaryColor;
}

/// Unplayed match extracted from `GET /tournaments/my-tournaments` where the
/// player's participation is assigned and status is non-terminal (`PENDING` or `IN_PROGRESS`).
final class UpcomingMatchItem {
  const UpcomingMatchItem({
    required this.tourKey,
    required this.tourName,
    required this.modality,
    this.primaryColor,
    this.secondaryColor,
    this.tertiaryColor,
    this.logoUrl,
    this.sponsorImageUrl,
    this.categoryName,
    this.stageKey,
    required this.stageName,
    this.stageFormat,
    this.stageMaxRound,
    required this.roundNumber,
    required this.matchKey,
    required this.status,
    required this.mySlot,
    this.slot1ParticipationKey,
    this.slot2ParticipationKey,
    required this.slot1Label,
    required this.slot2Label,
    this.slot1SeedNumber,
    this.slot2SeedNumber,
    this.scheduledAt,
    this.pitchName,
    required this.hasBothSlots,
  });

  final int tourKey;
  final String tourName;
  final String modality;
  final String? primaryColor;
  final String? secondaryColor;
  final String? tertiaryColor;
  final String? logoUrl;
  final String? sponsorImageUrl;
  final String? categoryName;
  final int? stageKey;
  final String stageName;
  final String? stageFormat;
  final int? stageMaxRound;
  final int roundNumber;
  final int matchKey;
  final String status;
  final int mySlot;
  final int? slot1ParticipationKey;
  final int? slot2ParticipationKey;
  final String slot1Label;
  final String slot2Label;
  final int? slot1SeedNumber;
  final int? slot2SeedNumber;
  final String? scheduledAt;
  final String? pitchName;
  final bool hasBothSlots;

  factory UpcomingMatchItem.fromJson(Map<String, Object?> json) {
    return UpcomingMatchItem(
      tourKey: jsonInt(json['tourKey']),
      tourName: jsonString(json['tourName'], 'Torneo'),
      modality: jsonString(json['modality'], 'SINGLES'),
      primaryColor: jsonNullableString(json['primaryColor']),
      secondaryColor: jsonNullableString(json['secondaryColor']),
      tertiaryColor: jsonNullableString(json['tertiaryColor']),
      logoUrl: jsonNullableString(json['logoUrl']),
      sponsorImageUrl: jsonNullableString(json['sponsorImageUrl']),
      categoryName: jsonNullableString(json['categoryName']),
      stageKey: jsonNullableInt(json['stageKey']),
      stageName: jsonString(json['stageName'], 'Fase'),
      stageFormat: jsonNullableString(json['stageFormat']),
      stageMaxRound: jsonNullableInt(json['stageMaxRound']),
      roundNumber: jsonInt(json['roundNumber'], 1),
      matchKey: jsonInt(json['matchKey']),
      status: jsonString(json['status'], 'PENDING'),
      mySlot: jsonInt(json['mySlot'], 1),
      slot1ParticipationKey: jsonNullableInt(json['slot1ParticipationKey']),
      slot2ParticipationKey: jsonNullableInt(json['slot2ParticipationKey']),
      slot1Label: jsonString(json['slot1Label'], 'Por definir'),
      slot2Label: jsonString(json['slot2Label'], 'Por definir'),
      slot1SeedNumber: jsonNullableInt(json['slot1SeedNumber']),
      slot2SeedNumber: jsonNullableInt(json['slot2SeedNumber']),
      scheduledAt: jsonNullableString(json['scheduledAt']),
      pitchName: jsonNullableString(json['pitchName']),
      hasBothSlots: jsonBool(json['hasBothSlots']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'tourKey': tourKey,
        'tourName': tourName,
        'modality': modality,
        'primaryColor': primaryColor,
        'secondaryColor': secondaryColor,
        'tertiaryColor': tertiaryColor,
        'logoUrl': logoUrl,
        'sponsorImageUrl': sponsorImageUrl,
        'categoryName': categoryName,
        'stageKey': stageKey,
        'stageName': stageName,
        'stageFormat': stageFormat,
        'stageMaxRound': stageMaxRound,
        'roundNumber': roundNumber,
        'matchKey': matchKey,
        'status': status,
        'mySlot': mySlot,
        'slot1ParticipationKey': slot1ParticipationKey,
        'slot2ParticipationKey': slot2ParticipationKey,
        'slot1Label': slot1Label,
        'slot2Label': slot2Label,
        'slot1SeedNumber': slot1SeedNumber,
        'slot2SeedNumber': slot2SeedNumber,
        'scheduledAt': scheduledAt,
        'pitchName': pitchName,
        'hasBothSlots': hasBothSlots,
      };

  static String _normalizeStatus(String raw) {
    final upper = raw.trim().toUpperCase();
    if (upper == 'PENDIENTE' || upper == 'PROGRAMADO') {
      return 'PENDING';
    }
    if (upper == 'EN_JUEGO') {
      return 'IN_PROGRESS';
    }
    return upper;
  }

  /// Parses all pending-to-play matches from the raw `GET /tournaments/my-tournaments` list.
  static List<UpcomingMatchItem> extractFromMyTournaments(
    List<Map<String, Object?>> tournaments,
  ) {
    final result = <UpcomingMatchItem>[];
    final seenMatchKeys = <int>{};

    for (final tour in tournaments) {
      final myParKey = jsonNullableInt(tour['myParticipationKey']);
      if (myParKey == null) continue;

      final tourKey = jsonInt(tour['tourKey']);
      final tourName = jsonString(tour['tourName'], 'Torneo');
      final modality = jsonString(tour['modality'], 'SINGLES');
      final primaryColor = jsonNullableString(tour['primaryColor']);
      final secondaryColor = jsonNullableString(tour['secondaryColor']);
      final tertiaryColor = jsonNullableString(tour['tertiaryColor']);
      final logoUrl = jsonNullableString(tour['logoUrl']) ??
          jsonNullableString(tour['logo']);
      final sponsorImageUrl = jsonNullableString(tour['sponsorImageUrl']) ??
          jsonNullableString(tour['sponsorImage']);
      final categoryName = jsonNullableString(tour['categoryName']);

      final rawStages = jsonMapList(tour['stages']);
      final stageByKey = <int, Map<String, Object?>>{
        for (final st in rawStages)
          if (jsonNullableInt(st['tournamentStageKey'] ?? st['stageKey']) !=
              null)
            jsonInt(st['tournamentStageKey'] ?? st['stageKey']): st,
      };

      for (final stage in rawStages) {
        final stageKey =
            jsonNullableInt(stage['tournamentStageKey'] ?? stage['stageKey']);
        final stageName = jsonString(stage['stageName'], 'Fase');
        final parentStageKey = jsonNullableInt(stage['parentStageKey']);
        final parentStage =
            parentStageKey != null ? stageByKey[parentStageKey] : null;
        final effectiveFormat = jsonNullableString(parentStage?['format']) ??
            jsonNullableString(stage['format']);

        final rawMatches = jsonMapList(stage['matches']);
        int? maxRound;
        for (final m in rawMatches) {
          final r = jsonNullableInt(m['roundNumber']);
          if (r != null && (maxRound == null || r > maxRound)) {
            maxRound = r;
          }
        }

        for (final match in rawMatches) {
          if (jsonBool(match['isBye']) ||
              jsonBool(match['isWalkover']) ||
              jsonBool(match['isRetired'])) {
            continue;
          }

          final status = _normalizeStatus(jsonString(match['status'], 'PENDING'));
          if (status != 'PENDING' && status != 'IN_PROGRESS') continue;

          final slots = jsonMapList(match['slots']);
          Map<String, Object?>? slot1;
          Map<String, Object?>? slot2;
          for (final s in slots) {
            final num = jsonInt(s['slotNumber']);
            if (num == 1) slot1 = s;
            if (num == 2) slot2 = s;
          }
          slot1 ??= slots.isNotEmpty ? slots[0] : null;
          slot2 ??= slots.length > 1 ? slots[1] : null;

          final s1Key = jsonNullableInt(slot1?['participationKey']);
          final s2Key = jsonNullableInt(slot2?['participationKey']);
          final mySlot = s1Key == myParKey
              ? 1
              : s2Key == myParKey
                  ? 2
                  : null;
          if (mySlot == null) continue;

          final matchKey = jsonInt(match['matchKey']);
          if (matchKey > 0 && !seenMatchKeys.add(matchKey)) continue;

          result.add(
            UpcomingMatchItem(
              tourKey: tourKey,
              tourName: tourName,
              modality: modality,
              primaryColor: primaryColor,
              secondaryColor: secondaryColor,
              tertiaryColor: tertiaryColor,
              logoUrl: logoUrl,
              sponsorImageUrl: sponsorImageUrl,
              categoryName: categoryName,
              stageKey: stageKey,
              stageName: stageName,
              stageFormat: effectiveFormat,
              stageMaxRound: maxRound,
              roundNumber: jsonInt(match['roundNumber'], 1),
              matchKey: matchKey,
              status: status,
              mySlot: mySlot,
              slot1ParticipationKey: s1Key,
              slot2ParticipationKey: s2Key,
              slot1Label: jsonString(
                slot1?['label'] ?? slot1?['participationLabel'],
                'Por definir',
              ),
              slot2Label: jsonString(
                slot2?['label'] ?? slot2?['participationLabel'],
                'Por definir',
              ),
              slot1SeedNumber: jsonNullableInt(slot1?['seedNumber']),
              slot2SeedNumber: jsonNullableInt(slot2?['seedNumber']),
              scheduledAt: jsonNullableString(match['scheduledAt']),
              pitchName: jsonNullableString(match['pitchName']),
              hasBothSlots: s1Key != null && s2Key != null,
            ),
          );
        }
      }
    }

    result.sort((a, b) {
      final aDate = a.scheduledAt ?? '';
      final bDate = b.scheduledAt ?? '';
      if (aDate.isNotEmpty && bDate.isNotEmpty) {
        final cmp = aDate.compareTo(bDate);
        if (cmp != 0) return cmp;
      } else if (aDate.isNotEmpty) {
        return -1;
      } else if (bDate.isNotEmpty) {
        return 1;
      }
      final tCmp = a.tourName.compareTo(b.tourName);
      if (tCmp != 0) return tCmp;
      final rCmp = a.roundNumber.compareTo(b.roundNumber);
      if (rCmp != 0) return rCmp;
      return a.matchKey.compareTo(b.matchKey);
    });

    return result;
  }
}
