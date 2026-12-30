final class SetScoreInput {
  const SetScoreInput({
    required this.slot1Games,
    required this.slot2Games,
    this.tiebreakWinnerSlot,
  });

  final int slot1Games;
  final int slot2Games;
  final int? tiebreakWinnerSlot;

  Map<String, Object?> toJson() => <String, Object?>{
        'slot1Games': slot1Games,
        'slot2Games': slot2Games,
        if (tiebreakWinnerSlot != null) 'tiebreakWinnerSlot': tiebreakWinnerSlot,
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
  });

  final int proposalKey;
  final String status;
  final int proposerSlot;
  final String? proposedStatus;
  final int? winnerSlot;
  final String? scoreFormatted;
  final String? disputeReason;
  final String? proposedByName;

  factory MatchProposalSummary.fromJson(Map<String, Object?> json) {
    final resultRaw = json['proposedResult'];
    String? score;
    String? proposedStatus = json['proposedStatus'] as String?;
    int? winnerSlot = (json['winnerSlot'] as num?)?.toInt();

    if (resultRaw is Map<String, Object?>) {
      proposedStatus ??= resultRaw['status'] as String?;
      winnerSlot ??= (resultRaw['winnerSlot'] as num?)?.toInt();
      final s = resultRaw['scoreFormatted'];
      if (s is String && s.trim().isNotEmpty) {
        score = s.trim();
      }
    }
    score ??= json['scoreFormatted'] as String?;

    return MatchProposalSummary(
      proposalKey: (json['proposalKey'] as num?)?.toInt() ?? 0,
      status: (json['status'] as String?) ?? 'PENDING',
      proposerSlot: (json['proposerSlot'] as num?)?.toInt() ?? 1,
      proposedStatus: proposedStatus,
      winnerSlot: winnerSlot,
      scoreFormatted: score,
      disputeReason: json['disputeReason'] as String?,
      proposedByName: json['proposedByName'] as String?,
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
    final proposalRaw = json['proposal'];
    return PendingResultItem(
      tourKey: (json['tourKey'] as num?)?.toInt() ?? 0,
      tourName: (json['tourName'] as String?) ?? 'Torneo',
      modality: (json['modality'] as String?) ?? 'SINGLES',
      stageName: (json['stageName'] as String?) ?? 'Fase',
      roundNumber: (json['roundNumber'] as num?)?.toInt() ?? 1,
      matchKey: (json['matchKey'] as num?)?.toInt() ?? 0,
      matchStatus: (json['matchStatus'] as String?) ?? '',
      mySlot: (json['mySlot'] as num?)?.toInt() ?? 1,
      slot1Label: (json['slot1Label'] as String?) ?? 'Jugador 1',
      slot2Label: (json['slot2Label'] as String?) ?? 'Jugador 2',
      proposal: proposalRaw is Map<String, Object?>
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

  factory PendingResultsPayload.fromJson(Map<String, Object?> json) {
    List<PendingResultItem> parseList(String key) {
      final raw = json[key];
      if (raw is! List<Object?>) return const <PendingResultItem>[];
      return raw
          .whereType<Map<String, Object?>>()
          .map(PendingResultItem.fromJson)
          .toList(growable: false);
    }

    final awaiting = parseList('awaitingMyConfirmation');
    final submitted = parseList('submittedByMe');
    final disputed = parseList('disputed');
    return PendingResultsPayload(
      awaitingMyConfirmation: awaiting,
      submittedByMe: submitted,
      disputed: disputed,
      totalActionable: (json['totalActionable'] as num?)?.toInt() ?? awaiting.length,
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
