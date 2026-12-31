import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../tournaments/domain/models/portal_tournament.dart';
import 'pending_results.dart';

const double kFlyerWidth = 1080;
const double kFlyerHeight = 1920;

const Color kFlyerBaseDark = Color(0xFF0B132B);
const Color kFlyerBaseDarkBottom = Color(0xFF070C1C);
const Color kFlyerDefaultPrimary = Color(0xFF041162);
const Color kFlyerDefaultSecondary = Color(0xFF0EA5E9);
const Color kFlyerDefaultTertiary = Color(0xFFFACC15);
const Color kFlyerFinishedGreen = Color(0xFF16A34A);
const Color kFlyerWarningAmber = Color(0xFFD97706);

/// Single player avatar entry for a flyer slot (1 in Singles, up to 2 in Doubles).
final class MatchFlyerPlayer {
  const MatchFlyerPlayer({
    required this.fullName,
    required this.initials,
    this.photoUrl,
  });

  final String fullName;
  final String initials;
  final String? photoUrl;
}

/// One side (slot 1 or slot 2) of a match displayed on the 9:16 flyer.
final class MatchFlyerSlot {
  const MatchFlyerSlot({
    required this.label,
    this.seedNumber,
    required this.players,
    this.isWinner = false,
  });

  final String label;
  final int? seedNumber;
  final List<MatchFlyerPlayer> players;
  final bool isWinner;

  String get plateTitle =>
      seedNumber != null ? '[$seedNumber] $label' : label;
}

/// Complete, strongly-typed data model for rendering and exporting a 1080×1920
/// match flyer faithful 1:1 to `front-tamanaco`'s `match-flyer-renderer.util.ts`.
final class MatchFlyerData {
  const MatchFlyerData({
    required this.tournamentName,
    this.tournamentLogoUrl,
    this.sponsorImageUrl,
    required this.phaseSubtitle,
    required this.primaryColor,
    required this.secondaryColor,
    required this.tertiaryColor,
    required this.slot1,
    required this.slot2,
    required this.isFinished,
    required this.isLive,
    required this.statusBadgeText,
    required this.scoreDisplay,
    required this.scheduleLine,
    required this.courtLine,
  });

  final String tournamentName;
  final String? tournamentLogoUrl;
  final String? sponsorImageUrl;
  final String phaseSubtitle;
  final Color primaryColor;
  final Color secondaryColor;
  final Color tertiaryColor;
  final MatchFlyerSlot slot1;
  final MatchFlyerSlot slot2;
  final bool isFinished;
  final bool isLive;
  final String statusBadgeText;
  final String scoreDisplay;
  final String scheduleLine;
  final String courtLine;

  /// True when the lower panel should show `MARCADOR OFICIAL` instead of
  /// `FECHA Y SEDE`.
  bool get showsScorePanel => isFinished || scoreDisplay.trim().isNotEmpty;

  String get filename => buildMatchFlyerFilename(slot1.label, slot2.label);

  MatchFlyerData copyWith({
    String? tournamentName,
    String? tournamentLogoUrl,
    String? sponsorImageUrl,
    String? phaseSubtitle,
    Color? primaryColor,
    Color? secondaryColor,
    Color? tertiaryColor,
    MatchFlyerSlot? slot1,
    MatchFlyerSlot? slot2,
    bool? isFinished,
    bool? isLive,
    String? statusBadgeText,
    String? scoreDisplay,
    String? scheduleLine,
    String? courtLine,
  }) {
    return MatchFlyerData(
      tournamentName: tournamentName ?? this.tournamentName,
      tournamentLogoUrl: tournamentLogoUrl ?? this.tournamentLogoUrl,
      sponsorImageUrl: sponsorImageUrl ?? this.sponsorImageUrl,
      phaseSubtitle: phaseSubtitle ?? this.phaseSubtitle,
      primaryColor: primaryColor ?? this.primaryColor,
      secondaryColor: secondaryColor ?? this.secondaryColor,
      tertiaryColor: tertiaryColor ?? this.tertiaryColor,
      slot1: slot1 ?? this.slot1,
      slot2: slot2 ?? this.slot2,
      isFinished: isFinished ?? this.isFinished,
      isLive: isLive ?? this.isLive,
      statusBadgeText: statusBadgeText ?? this.statusBadgeText,
      scoreDisplay: scoreDisplay ?? this.scoreDisplay,
      scheduleLine: scheduleLine ?? this.scheduleLine,
      courtLine: courtLine ?? this.courtLine,
    );
  }
}

/// Parses a `#RRGGBB` hex color string or returns `null` if invalid.
Color? parseFlyerHexColor(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(trimmed)) {
    return null;
  }
  final value = int.tryParse('FF${trimmed.substring(1)}', radix: 16);
  return value == null ? null : Color(value);
}

/// Computes WCAG 2.1 contrast ratio (1..21) between two opaque colors.
double flyerContrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

/// Picks `#0B132B` or `#FFFFFF` for optimal WCAG 2.1 contrast on [background].
Color pickFlyerContrastColor(Color background) {
  final contrastWhite = flyerContrastRatio(background, Colors.white);
  final contrastDark = flyerContrastRatio(background, kFlyerBaseDark);
  return contrastDark >= contrastWhite ? kFlyerBaseDark : Colors.white;
}

/// Extracts 2-character initials matching `getPersonInitials` in `front-tamanaco`.
String getPersonInitials(String name) {
  final cleaned = name
      .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), ' ')
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList(growable: false);
  if (cleaned.isEmpty) return '??';
  if (cleaned.length == 1) {
    final word = cleaned.first;
    final chars = word.runes.toList(growable: false);
    final count = chars.length >= 2 ? 2 : chars.length;
    return String.fromCharCodes(chars.take(count)).toUpperCase();
  }
  final firstChar = String.fromCharCode(cleaned.first.runes.first);
  final lastChar = String.fromCharCode(cleaned.last.runes.first);
  return '$firstChar$lastChar'.toUpperCase();
}

const Map<String, String> _diacriticMap = <String, String>{
  'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a', 'ã': 'a', 'å': 'a',
  'Á': 'A', 'À': 'A', 'Ä': 'A', 'Â': 'A', 'Ã': 'A', 'Å': 'A',
  'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e',
  'É': 'E', 'È': 'E', 'Ë': 'E', 'Ê': 'E',
  'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i',
  'Í': 'I', 'Ì': 'I', 'Ï': 'I', 'Î': 'I',
  'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o', 'õ': 'o',
  'Ó': 'O', 'Ò': 'O', 'Ö': 'O', 'Ô': 'O', 'Õ': 'O',
  'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u',
  'Ú': 'U', 'Ù': 'U', 'Ü': 'U', 'Û': 'U',
  'ñ': 'n', 'Ñ': 'N', 'ç': 'c', 'Ç': 'C',
  'ý': 'y', 'ÿ': 'y', 'Ý': 'Y',
};

String _stripDiacritics(String input) {
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    final ch = String.fromCharCode(rune);
    buffer.write(_diacriticMap[ch] ?? ch);
  }
  return buffer.toString();
}

String _sanitizeFilenameSegment(String raw, String fallback) {
  final stripped = _stripDiacritics(raw);
  final normalized = stripped
      .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_')
      .replaceAll(RegExp(r'_+'), '_')
      .replaceAll(RegExp(r'^_|_$'), '');
  if (normalized.isEmpty) return fallback;
  return normalized.length > 48 ? normalized.substring(0, 48) : normalized;
}

/// Builds a sanitized PNG filename matching `buildMatchFlyerFilename` on web:
/// `Flyer_Partido_<Jugador1>_vs_<Jugador2>.png`.
String buildMatchFlyerFilename(String slot1Label, String slot2Label) {
  final p1 = _sanitizeFilenameSegment(slot1Label, 'Jugador_1');
  final p2 = _sanitizeFilenameSegment(slot2Label, 'Jugador_2');
  return 'Flyer_Partido_${p1}_vs_$p2.png';
}

/// Derives the uppercase phase/round/category/modality ribbon subtitle matching
/// `deriveMatchPhaseSubtitle` in `front-tamanaco`.
String deriveMatchPhaseSubtitle({
  int? stageKey,
  String? stageName,
  String? stageFormat,
  required int roundNumber,
  int? stageMaxRound,
  List<PortalStageSummary> stages = const <PortalStageSummary>[],
  String? categoryName,
  required String modality,
}) {
  PortalStageSummary? stage;
  if (stageKey != null) {
    for (final s in stages) {
      if (s.stageKey == stageKey) {
        stage = s;
        break;
      }
    }
  }
  if (stage == null && stageName != null && stageName.trim().isNotEmpty) {
    final normalizedName = stageName.trim().toLowerCase();
    for (final s in stages) {
      if (s.stageName.trim().toLowerCase() == normalizedName) {
        stage = s;
        break;
      }
    }
  }

  PortalStageSummary? parent;
  if (stage?.parentStageKey != null) {
    for (final s in stages) {
      if (s.stageKey == stage!.parentStageKey) {
        parent = s;
        break;
      }
    }
  }

  final effectiveFormat = (parent?.format.isNotEmpty == true
          ? parent!.format
          : stage?.format.isNotEmpty == true
              ? stage!.format
              : (stageFormat?.trim().isNotEmpty == true
                  ? stageFormat!.trim()
                  : 'SINGLE_ELIMINATION'))
      .toUpperCase();

  final String phaseLabel;
  if (effectiveFormat == 'ROUND_ROBIN' || effectiveFormat == 'SWISS') {
    final resolvedGroupName = (stage?.stageName.trim().isNotEmpty == true
            ? stage!.stageName.trim()
            : stageName?.trim().isNotEmpty == true
                ? stageName!.trim()
                : 'FASE DE GRUPOS');
    phaseLabel = '$resolvedGroupName · RONDA $roundNumber';
  } else {
    final distinctRounds = stage != null
        ? (stage.matches.map((m) => m.roundNumber).toSet().toList()..sort())
        : const <int>[];
    final maxRound = distinctRounds.isNotEmpty
        ? distinctRounds.last
        : (stageMaxRound ?? roundNumber);
    final fromEnd = maxRound - roundNumber;
    if (fromEnd == 0) {
      phaseLabel = 'FINAL';
    } else if (fromEnd == 1) {
      phaseLabel = 'SEMIFINAL';
    } else if (fromEnd == 2) {
      phaseLabel = 'CUARTOS DE FINAL';
    } else if (fromEnd == 3) {
      phaseLabel = 'OCTAVOS DE FINAL';
    } else {
      phaseLabel = 'RONDA $roundNumber';
    }
  }

  final category = categoryName?.trim() ?? '';
  final modalityLabel =
      modality.trim().toUpperCase() == 'DOUBLES' ? 'DOBLES' : 'SINGLES';
  final parts = <String>[
    phaseLabel,
    if (category.isNotEmpty) category,
    modalityLabel,
  ];
  return parts.join(' · ').toUpperCase();
}

/// Formats set scores for the flyer scoreboard matching `formatFlyerSets` on web:
/// e.g. `6-4   7-6(5)`, `W.O.`, `RET.`, `6-4   3-2 (RET)`.
String formatFlyerSets({
  List<SetScoreInput> sets = const <SetScoreInput>[],
  bool isWalkover = false,
  bool isRetired = false,
  String? fallbackScore,
}) {
  if (isWalkover && sets.isEmpty) {
    return 'W.O.';
  }
  if (sets.isEmpty) {
    if (isRetired) return 'RET.';
    final raw = fallbackScore?.trim() ?? '';
    if (raw.isEmpty) return '';
    // Normalize comma-separated fallback scores (`6-4, 7-6(5)`) to wide spacing.
    return raw.replaceAll(RegExp(r'\s*,\s*'), '   ');
  }
  final ordered = List<SetScoreInput>.from(sets)
    ..sort((a, b) => a.setNumber.compareTo(b.setNumber));
  final formatted = ordered.map((s) {
    final base = '${s.gamesPlayerOne}-${s.gamesPlayerTwo}';
    if ((s.tieBreak == true || s.superTieBreak == true) &&
        s.tiePlayerOne != null &&
        s.tiePlayerTwo != null) {
      final loserPts = math.min(s.tiePlayerOne!, s.tiePlayerTwo!);
      return '$base($loserPts)';
    }
    return base;
  }).join('   ');
  return isRetired ? '$formatted (RET)' : formatted;
}

const List<String> _esVeMonths = <String>[
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

/// Formats an ISO timestamp into Spanish (`es_VE`) style for the flyer:
/// e.g. `30 DIC · 4:00 PM`.
String formatFlyerScheduledDate(String? iso) {
  if (iso == null || iso.trim().isEmpty) return '';
  final dt = DateTime.tryParse(iso.trim())?.toLocal();
  if (dt == null) return '';
  final day = dt.day.toString().padLeft(2, '0');
  final month = _esVeMonths[dt.month - 1];
  final hour24 = dt.hour;
  final isPm = hour24 >= 12;
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  final minute = dt.minute.toString().padLeft(2, '0');
  final period = isPm ? 'PM' : 'AM';
  return '$day $month · $hour12:$minute $period';
}

/// Resolves player avatar entries from tournament `participations` or falls back
/// to splitting the slot label on `/` (Doubles) with initials only.
List<MatchFlyerPlayer> resolveFlyerSlotPlayers({
  int? participationKey,
  required String fallbackLabel,
  List<PortalParticipant> participations = const <PortalParticipant>[],
}) {
  if (participationKey != null) {
    for (final par in participations) {
      if (par.partKey == participationKey && par.players.isNotEmpty) {
        return par.players
            .take(2)
            .map(
              (pl) => MatchFlyerPlayer(
                fullName: pl.fullName,
                initials: getPersonInitials(pl.fullName),
                photoUrl: pl.photoUrl?.trim().isNotEmpty == true
                    ? pl.photoUrl!.trim()
                    : null,
              ),
            )
            .toList(growable: false);
      }
    }
  }

  final rawLabel = fallbackLabel.trim().isEmpty ? 'Por definir' : fallbackLabel;
  final splitNames = rawLabel
      .split('/')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList(growable: false);
  if (splitNames.isEmpty) {
    return const <MatchFlyerPlayer>[
      MatchFlyerPlayer(fullName: 'Por definir', initials: 'PD'),
    ];
  }
  return splitNames
      .take(2)
      .map(
        (name) => MatchFlyerPlayer(
          fullName: name,
          initials: getPersonInitials(name),
        ),
      )
      .toList(growable: false);
}

/// Builds [MatchFlyerData] with exact parity to `buildMatchFlyerData` on web.
MatchFlyerData buildMatchFlyerData({
  required String tourName,
  required String modality,
  String? logoUrl,
  String? sponsorImageUrl,
  String? primaryColor,
  String? secondaryColor,
  String? tertiaryColor,
  String? categoryName,
  int? stageKey,
  String? stageName,
  String? stageFormat,
  required int roundNumber,
  int? stageMaxRound,
  List<PortalStageSummary> stages = const <PortalStageSummary>[],
  List<PortalParticipant> participations = const <PortalParticipant>[],
  required String status,
  bool isWalkover = false,
  bool isRetired = false,
  int? slot1ParticipationKey,
  int? slot2ParticipationKey,
  required String slot1Label,
  required String slot2Label,
  int? slot1SeedNumber,
  int? slot2SeedNumber,
  bool slot1IsWinner = false,
  bool slot2IsWinner = false,
  List<SetScoreInput> sets = const <SetScoreInput>[],
  String? fallbackScoreLabel,
  String? scheduledAt,
  String? pitchName,
  String? scheduleOverride,
  String? courtOverride,
}) {
  final normalizedStatus = status.trim().toUpperCase();
  final effectiveWalkover = isWalkover || normalizedStatus == 'WALKOVER';
  final effectiveRetired = isRetired || normalizedStatus == 'RETIRED';
  final isFinished = normalizedStatus == 'COMPLETED' ||
      normalizedStatus == 'WALKOVER' ||
      normalizedStatus == 'RETIRED';
  final isLive = normalizedStatus == 'IN_PROGRESS';

  final String statusBadgeText;
  if (effectiveWalkover) {
    statusBadgeText = 'WALKOVER';
  } else if (effectiveRetired) {
    statusBadgeText = 'RETIRO';
  } else if (normalizedStatus == 'COMPLETED') {
    statusBadgeText = 'FINALIZADO';
  } else if (isLive) {
    statusBadgeText = 'EN VIVO';
  } else {
    statusBadgeText = 'PRÓXIMO PARTIDO';
  }

  final defaultSchedule = formatFlyerScheduledDate(scheduledAt);
  final resolvedSchedule = scheduleOverride?.trim().isNotEmpty == true
      ? scheduleOverride!.trim()
      : (defaultSchedule.isNotEmpty ? defaultSchedule : 'Fecha por confirmar');
  final resolvedCourt = courtOverride?.trim().isNotEmpty == true
      ? courtOverride!.trim()
      : (pitchName?.trim() ?? '');

  return MatchFlyerData(
    tournamentName:
        tourName.trim().isEmpty ? 'Torneo Tamanaco' : tourName.trim(),
    tournamentLogoUrl: logoUrl?.trim().isNotEmpty == true ? logoUrl!.trim() : null,
    sponsorImageUrl: sponsorImageUrl?.trim().isNotEmpty == true
        ? sponsorImageUrl!.trim()
        : null,
    phaseSubtitle: deriveMatchPhaseSubtitle(
      stageKey: stageKey,
      stageName: stageName,
      stageFormat: stageFormat,
      roundNumber: roundNumber,
      stageMaxRound: stageMaxRound,
      stages: stages,
      categoryName: categoryName,
      modality: modality,
    ),
    primaryColor: parseFlyerHexColor(primaryColor) ?? kFlyerDefaultPrimary,
    secondaryColor:
        parseFlyerHexColor(secondaryColor) ?? kFlyerDefaultSecondary,
    tertiaryColor: parseFlyerHexColor(tertiaryColor) ?? kFlyerDefaultTertiary,
    slot1: MatchFlyerSlot(
      label: slot1Label.trim().isEmpty ? 'Por definir' : slot1Label.trim(),
      seedNumber: slot1SeedNumber,
      players: resolveFlyerSlotPlayers(
        participationKey: slot1ParticipationKey,
        fallbackLabel: slot1Label,
        participations: participations,
      ),
      isWinner: slot1IsWinner,
    ),
    slot2: MatchFlyerSlot(
      label: slot2Label.trim().isEmpty ? 'Por definir' : slot2Label.trim(),
      seedNumber: slot2SeedNumber,
      players: resolveFlyerSlotPlayers(
        participationKey: slot2ParticipationKey,
        fallbackLabel: slot2Label,
        participations: participations,
      ),
      isWinner: slot2IsWinner,
    ),
    isFinished: isFinished,
    isLive: isLive,
    statusBadgeText: statusBadgeText,
    scoreDisplay: formatFlyerSets(
      sets: sets,
      isWalkover: effectiveWalkover,
      isRetired: effectiveRetired,
      fallbackScore: fallbackScoreLabel,
    ),
    scheduleLine: resolvedSchedule,
    courtLine: resolvedCourt,
  );
}
