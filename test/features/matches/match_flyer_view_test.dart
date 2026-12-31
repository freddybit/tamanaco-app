import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamanaco_app/features/matches/domain/models/match_flyer_data.dart';
import 'package:tamanaco_app/features/matches/domain/models/pending_results.dart';
import 'package:tamanaco_app/features/matches/presentation/views/match_flyer_view.dart';
import 'package:tamanaco_app/features/matches/presentation/widgets/match_flyer_canvas.dart';

void main() {
  void setMobileViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> pumpFlyerView(WidgetTester tester, Widget view) async {
    await tester.pumpWidget(MaterialApp(home: view));
    await tester.pump();
    for (var i = 0; i < 40; i++) {
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) {
        break;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  testWidgets(
      'MatchFlyerView renders upcoming Singles 9:16 without overflow at 360x800 and updates schedule/court live',
      (tester) async {
    setMobileViewport(tester);

    final upcomingData = buildMatchFlyerData(
      tourName: 'Copa Apertura Tamanaco 2026',
      modality: 'SINGLES',
      primaryColor: '#041162',
      secondaryColor: '#0EA5E9',
      tertiaryColor: '#FACC15',
      categoryName: '1ra Categoría Masculino',
      stageName: 'Grupo A',
      stageFormat: 'ROUND_ROBIN',
      roundNumber: 2,
      status: 'PENDING',
      slot1Label: 'Carlos Mendoza',
      slot2Label: 'Mateo Briceño',
      slot1SeedNumber: 1,
      slot2SeedNumber: 4,
      scheduledAt: '2026-12-30T20:00:00.000Z',
      pitchName: 'Cancha 2',
    );

    Uint8List? exportedBytes;
    String? exportedFilename;

    await pumpFlyerView(
      tester,
      MatchFlyerView(
        data: upcomingData,
        imageBytesLoader: (_) async => null,
        onShareOverride: (bytes, filename, _) async {
          exportedBytes = bytes;
          exportedFilename = filename;
        },
      ),
    );

    expect(find.byType(MatchFlyerCanvas), findsOneWidget);
    final aspectRatio = tester.widget<AspectRatio>(find.byType(AspectRatio));
    expect(aspectRatio.aspectRatio, closeTo(9 / 16, 0.001));

    expect(find.text('Fecha y hora (opcional)'), findsOneWidget);
    expect(find.text('Cancha (opcional)'), findsOneWidget);
    expect(
      find.text('Flyer_Partido_Carlos_Mendoza_vs_Mateo_Briceno.png'),
      findsOneWidget,
    );

    // Live edit schedule and court overrides
    await tester.enterText(find.byType(TextField).first, '31 DIC · 5:30 PM');
    await tester.enterText(find.byType(TextField).last, 'Cancha Central');
    await tester.pumpAndSettle();

    final canvasWidget =
        tester.widget<MatchFlyerCanvas>(find.byType(MatchFlyerCanvas));
    expect(canvasWidget.data.scheduleLine, '31 DIC · 5:30 PM');
    expect(canvasWidget.data.courtLine, 'Cancha Central');
    expect(tester.takeException(), isNull);

    // Verify offscreen 1080x1920 PNG export
    await tester.runAsync(() async {
      final png = await renderMatchFlyerToPngBytes(
        data: canvasWidget.data,
        images: const MatchFlyerLoadedImages(),
      );
      exportedBytes = png;
      exportedFilename = canvasWidget.data.filename;
      final codec = await ui.instantiateImageCodec(png);
      final frame = await codec.getNextFrame();
      expect(frame.image.width, 1080);
      expect(frame.image.height, 1920);
      frame.image.dispose();
      codec.dispose();
    });

    expect(exportedBytes, isNotNull);
    expect(exportedBytes!.length, greaterThan(1000));
    expect(
      exportedFilename,
      'Flyer_Partido_Carlos_Mendoza_vs_Mateo_Briceno.png',
    );
  });

  testWidgets(
      'MatchFlyerView renders finished Singles 9:16 without schedule inputs and without overflow at 360x800',
      (tester) async {
    setMobileViewport(tester);

    final finishedSingles = buildMatchFlyerData(
      tourName: 'Open Tamanaco',
      modality: 'SINGLES',
      primaryColor: '#1C47C6',
      secondaryColor: '#15803D',
      tertiaryColor: '#FACC15',
      categoryName: '2da Categoría',
      stageName: 'Llave Principal',
      stageFormat: 'SINGLE_ELIMINATION',
      roundNumber: 3,
      stageMaxRound: 3,
      status: 'COMPLETED',
      slot1Label: 'Carlos Mendoza',
      slot2Label: 'Luis Paz',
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

    await pumpFlyerView(
      tester,
      MatchFlyerView(
        data: finishedSingles,
        imageBytesLoader: (_) async => null,
      ),
    );

    expect(find.byType(MatchFlyerCanvas), findsOneWidget);
    expect(find.text('Fecha y hora (opcional)'), findsNothing);
    expect(find.text('Cancha (opcional)'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'MatchFlyerView renders finished Doubles 9:16 without overflow and notifies SnackBar on photo fallback',
      (tester) async {
    setMobileViewport(tester);

    final finishedDoubles = MatchFlyerData(
      tournamentName: 'Copa Dobles Tamanaco',
      phaseSubtitle: 'SEMIFINAL · 1RA CATEGORÍA · DOBLES',
      primaryColor: const Color(0xFF041162),
      secondaryColor: const Color(0xFF0EA5E9),
      tertiaryColor: const Color(0xFFFACC15),
      slot1: const MatchFlyerSlot(
        label: 'José A. / Luis P.',
        seedNumber: 1,
        isWinner: true,
        players: <MatchFlyerPlayer>[
          MatchFlyerPlayer(
            fullName: 'José Álvarez',
            initials: 'JÁ',
            photoUrl: 'https://cdn.example.com/missing-photo.webp',
          ),
          MatchFlyerPlayer(
            fullName: 'Luis Pérez',
            initials: 'LP',
          ),
        ],
      ),
      slot2: const MatchFlyerSlot(
        label: 'Andrés R. / Diego M.',
        seedNumber: 2,
        players: <MatchFlyerPlayer>[
          MatchFlyerPlayer(fullName: 'Andrés Rojas', initials: 'AR'),
          MatchFlyerPlayer(fullName: 'Diego Morales', initials: 'DM'),
        ],
      ),
      isFinished: true,
      isLive: false,
      statusBadgeText: 'FINALIZADO',
      scoreDisplay: '6-4   7-6(5)',
      scheduleLine: 'Fecha por confirmar',
      courtLine: '',
    );

    await pumpFlyerView(
      tester,
      MatchFlyerView(
        data: finishedDoubles,
        imageBytesLoader: (_) async => null,
      ),
    );

    expect(find.byType(MatchFlyerCanvas), findsOneWidget);
    expect(
      find.text(
        'Una o más fotos no pudieron descargarse y se reemplazaron por iniciales.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Flyer_Partido_Jose_A_Luis_P_vs_Andres_R_Diego_M.png'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
