import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamanaco_app/features/matches/domain/models/match_flyer_data.dart';
import 'package:tamanaco_app/features/matches/domain/models/pending_results.dart';
import 'package:tamanaco_app/features/tournaments/domain/models/portal_tournament.dart';

void main() {
  group('getPersonInitials', () {
    test('extracts 2-character initials for full, single, and empty names', () {
      expect(getPersonInitials('Carlos Mendoza'), 'CM');
      expect(getPersonInitials('María José Pérez'), 'MP');
      expect(getPersonInitials('Ana'), 'AN');
      expect(getPersonInitials('A'), 'A');
      expect(getPersonInitials(''), '??');
      expect(getPersonInitials('   ---  '), '??');
    });
  });

  group('buildMatchFlyerFilename', () {
    test('sanitizes accents, doubles slashes, and empty labels', () {
      expect(
        buildMatchFlyerFilename('Carlos Mendoza', 'Mateo Briceño'),
        'Flyer_Partido_Carlos_Mendoza_vs_Mateo_Briceno.png',
      );
      expect(
        buildMatchFlyerFilename(
          'José A. / Luis P.',
          'Andrés R. / Diego M.',
        ),
        'Flyer_Partido_Jose_A_Luis_P_vs_Andres_R_Diego_M.png',
      );
      expect(
        buildMatchFlyerFilename('', '   '),
        'Flyer_Partido_Jugador_1_vs_Jugador_2.png',
      );
    });
  });

  group('deriveMatchPhaseSubtitle', () {
    const knockoutStages = <PortalStageSummary>[
      PortalStageSummary(
        stageKey: 3,
        stageName: 'Llave Principal',
        format: 'SINGLE_ELIMINATION',
        matches: <PortalStageMatch>[
          PortalStageMatch(
            matchKey: 1,
            roundNumber: 1,
            status: 'COMPLETED',
            sideALabel: 'A',
            sideBLabel: 'B',
          ),
          PortalStageMatch(
            matchKey: 2,
            roundNumber: 2,
            status: 'COMPLETED',
            sideALabel: 'A',
            sideBLabel: 'C',
          ),
          PortalStageMatch(
            matchKey: 3,
            roundNumber: 3,
            status: 'COMPLETED',
            sideALabel: 'A',
            sideBLabel: 'D',
          ),
          PortalStageMatch(
            matchKey: 4,
            roundNumber: 4,
            status: 'PENDING',
            sideALabel: 'A',
            sideBLabel: 'E',
          ),
        ],
      ),
    ];

    test('derives Final, Semifinal, Quarterfinal, and Round of 16', () {
      expect(
        deriveMatchPhaseSubtitle(
          stageKey: 3,
          roundNumber: 4,
          stages: knockoutStages,
          categoryName: '1ra Categoría Masculino',
          modality: 'SINGLES',
        ),
        'FINAL · 1RA CATEGORÍA MASCULINO · SINGLES',
      );
      expect(
        deriveMatchPhaseSubtitle(
          stageKey: 3,
          roundNumber: 3,
          stages: knockoutStages,
          categoryName: '1ra Categoría Masculino',
          modality: 'SINGLES',
        ),
        'SEMIFINAL · 1RA CATEGORÍA MASCULINO · SINGLES',
      );
      expect(
        deriveMatchPhaseSubtitle(
          stageKey: 3,
          roundNumber: 2,
          stages: knockoutStages,
          categoryName: '1ra Categoría Masculino',
          modality: 'SINGLES',
        ),
        'CUARTOS DE FINAL · 1RA CATEGORÍA MASCULINO · SINGLES',
      );
      expect(
        deriveMatchPhaseSubtitle(
          stageKey: 3,
          roundNumber: 1,
          stages: knockoutStages,
          categoryName: '1ra Categoría Masculino',
          modality: 'SINGLES',
        ),
        'OCTAVOS DE FINAL · 1RA CATEGORÍA MASCULINO · SINGLES',
      );
    });

    test('derives group stage subtitle for Round-Robin Doubles', () {
      const groupStages = <PortalStageSummary>[
        PortalStageSummary(
          stageKey: 10,
          stageName: 'Fase de Grupos',
          format: 'ROUND_ROBIN',
          matches: <PortalStageMatch>[],
        ),
        PortalStageSummary(
          stageKey: 11,
          stageName: 'Grupo A',
          format: 'ROUND_ROBIN',
          parentStageKey: 10,
          matches: <PortalStageMatch>[],
        ),
      ];

      expect(
        deriveMatchPhaseSubtitle(
          stageKey: 11,
          roundNumber: 2,
          stages: groupStages,
          categoryName: '1ra Categoría Masculino',
          modality: 'DOUBLES',
        ),
        'GRUPO A · RONDA 2 · 1RA CATEGORÍA MASCULINO · DOBLES',
      );
    });
  });

  group('formatFlyerSets', () {
    test('formats normal sets with tie-breaks, walkover, and retired', () {
      const sets = <SetScoreInput>[
        SetScoreInput(setNumber: 1, gamesPlayerOne: 6, gamesPlayerTwo: 4),
        SetScoreInput(
          setNumber: 2,
          gamesPlayerOne: 7,
          gamesPlayerTwo: 6,
          tieBreak: true,
          tiePlayerOne: 7,
          tiePlayerTwo: 5,
        ),
      ];

      expect(formatFlyerSets(sets: sets), '6-4   7-6(5)');
      expect(
        formatFlyerSets(isWalkover: true),
        'W.O.',
      );
      expect(
        formatFlyerSets(isRetired: true),
        'RET.',
      );
      expect(
        formatFlyerSets(sets: sets, isRetired: true),
        '6-4   7-6(5) (RET)',
      );
      expect(formatFlyerSets(), '');
    });
  });

  group('buildMatchFlyerData & contrast', () {
    test('picks high-contrast ink for light and dark colors', () {
      expect(
        pickFlyerContrastColor(const Color(0xFFFACC15)),
        kFlyerBaseDark,
      );
      expect(
        pickFlyerContrastColor(const Color(0xFF041162)),
        Colors.white,
      );
    });

    test('builds finished and upcoming flyer data with photos and overrides',
        () {
      const participations = <PortalParticipant>[
        PortalParticipant(
          partKey: 10,
          label: 'Carlos Mendoza',
          players: <PortalParticipantPlayer>[
            PortalParticipantPlayer(
              profileKey: 100,
              fullName: 'Carlos Mendoza',
              photoUrl: 'https://cdn.example.com/carlos.webp',
            ),
          ],
        ),
        PortalParticipant(
          partKey: 20,
          label: 'Mateo Briceño',
          players: <PortalParticipantPlayer>[
            PortalParticipantPlayer(
              profileKey: 200,
              fullName: 'Mateo Briceño',
            ),
          ],
        ),
      ];

      final finished = buildMatchFlyerData(
        tourName: 'Copa Apertura Tamanaco 2026',
        modality: 'SINGLES',
        primaryColor: '#041162',
        secondaryColor: '#0ea5e9',
        tertiaryColor: '#facc15',
        categoryName: '1ra Categoría',
        stageName: 'Grupo A',
        stageFormat: 'ROUND_ROBIN',
        roundNumber: 1,
        participations: participations,
        status: 'COMPLETED',
        slot1ParticipationKey: 10,
        slot2ParticipationKey: 20,
        slot1Label: 'Carlos Mendoza',
        slot2Label: 'Mateo Briceño',
        slot1SeedNumber: 1,
        slot2SeedNumber: 2,
        slot1IsWinner: true,
        sets: const <SetScoreInput>[
          SetScoreInput(setNumber: 1, gamesPlayerOne: 6, gamesPlayerTwo: 4),
          SetScoreInput(
            setNumber: 2,
            gamesPlayerOne: 7,
            gamesPlayerTwo: 6,
            tieBreak: true,
            tiePlayerOne: 7,
            tiePlayerTwo: 5,
          ),
        ],
      );

      expect(finished.isFinished, isTrue);
      expect(finished.showsScorePanel, isTrue);
      expect(finished.statusBadgeText, 'FINALIZADO');
      expect(finished.scoreDisplay, '6-4   7-6(5)');
      expect(finished.slot1.isWinner, isTrue);
      expect(finished.slot1.plateTitle, '[1] Carlos Mendoza');
      expect(
        finished.slot1.players.first.photoUrl,
        'https://cdn.example.com/carlos.webp',
      );
      expect(finished.slot2.players.first.photoUrl, isNull);
      expect(finished.slot2.players.first.initials, 'MB');

      final upcoming = buildMatchFlyerData(
        tourName: 'Copa Apertura Tamanaco 2026',
        modality: 'SINGLES',
        stageName: 'Grupo A',
        stageFormat: 'ROUND_ROBIN',
        roundNumber: 2,
        status: 'PENDING',
        slot1Label: 'Carlos Mendoza',
        slot2Label: 'Mateo Briceño',
        scheduleOverride: '30 DIC · 4:00 PM',
        courtOverride: 'Cancha Central',
      );

      expect(upcoming.isFinished, isFalse);
      expect(upcoming.showsScorePanel, isFalse);
      expect(upcoming.statusBadgeText, 'PRÓXIMO PARTIDO');
      expect(upcoming.scheduleLine, '30 DIC · 4:00 PM');
      expect(upcoming.courtLine, 'Cancha Central');
    });
  });
}
