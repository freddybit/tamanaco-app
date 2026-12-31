import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tamanaco_app/app.dart';
import 'package:tamanaco_app/core/storage/local_cache_store.dart';
import 'package:tamanaco_app/core/theme/app_theme.dart';
import 'package:tamanaco_app/core/theme/theme_controller.dart';
import 'package:tamanaco_app/core/widgets/async_state_view.dart';
import 'package:tamanaco_app/core/widgets/cache_banner.dart';
import 'package:tamanaco_app/core/widgets/offline_guard.dart';
import 'package:tamanaco_app/core/widgets/shimmer_skeleton.dart';
import 'package:tamanaco_app/features/matches/data/repositories/matches_repository.dart';
import 'package:tamanaco_app/features/matches/data/services/matches_remote_service.dart';
import 'package:tamanaco_app/features/matches/domain/models/pending_results.dart';
import 'package:tamanaco_app/features/matches/presentation/view_models/matches_view_model.dart';
import 'package:tamanaco_app/features/matches/presentation/views/pending_results_view.dart';
import 'package:tamanaco_app/features/notifications/data/repositories/notifications_repository.dart';
import 'package:tamanaco_app/features/notifications/data/services/local_notification_service.dart';
import 'package:tamanaco_app/features/notifications/domain/models/notification_models.dart';
import 'package:tamanaco_app/features/notifications/presentation/view_models/notifications_view_model.dart';
import 'package:tamanaco_app/features/notifications/presentation/views/notifications_settings_view.dart';

final class _TestNotificationGateway implements NotificationGateway {
  int sentCount = 0;

  @override
  Future<bool?> areNotificationsEnabled() async => true;

  @override
  Future<void> cancel(int id) async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<String?> getLaunchPayload() async => null;

  @override
  Future<void> initialize({
    required void Function(String? payload) onNotificationTap,
  }) async {}

  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<void> scheduleAt({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledLocal,
    required NotificationChannelSpec channel,
    String? payload,
  }) async {}

  @override
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    required NotificationChannelSpec channel,
    String? payload,
  }) async {
    sentCount += 1;
  }
}

final class _EmptyCacheStore implements LocalCacheStore {
  @override
  Future<void> clearAll() async {}

  @override
  Future<CacheEntry?> readJson(String key) async => null;

  @override
  Future<void> remove(String key) async {}

  @override
  Future<void> writeJson(String key, Object jsonValue) async {}
}

final class _EmptyMatchesRemoteService extends MatchesRemoteService {
  _EmptyMatchesRemoteService() : super(dio: Dio());

  @override
  Future<PendingResultsPayload> getPendingResults() async =>
      const PendingResultsPayload.empty();

  @override
  Future<List<Map<String, Object?>>> getMyTournamentsRaw() async =>
      const <Map<String, Object?>>[];
}

void main() {
  testWidgets('renders 4-tab player shell in light mode without Cuenta tab',
      (tester) async {
    await tester.pumpWidget(const TamanacoApp());
    await tester.pumpAndSettle();

    expect(find.byType(NavigationDestination), findsNWidgets(4));
    expect(find.text('Torneos'), findsWidgets);
    expect(find.text('Partidos'), findsOneWidget);
    expect(find.text('Jugadores'), findsOneWidget);
    expect(find.text('Perfil'), findsOneWidget);
    expect(find.text('Cuenta'), findsNothing);

    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    expect(find.text('Mi Perfil'), findsWidgets);
  });

  testWidgets('renders 4-tab shell and Appearance selector in dark mode',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      ThemeController.storageKey: 'dark',
    });
    final themeController = ThemeController();
    await themeController.load();

    await tester.pumpWidget(
      ChangeNotifierProvider<ThemeController>.value(
        value: themeController,
        child: const TamanacoApp(),
      ),
    );
    await tester.pumpAndSettle();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);

    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    expect(find.text('Apariencia'), findsOneWidget);
    expect(find.text('Claro'), findsOneWidget);
    expect(find.text('Oscuro'), findsOneWidget);
    expect(find.text('Sistema'), findsOneWidget);
  });

  testWidgets('PendingResultsView does not crash in loading or empty state',
      (tester) async {
    final vm = MatchesViewModel(
      repository: MatchesRepository(
        remoteService: _EmptyMatchesRemoteService(),
        cacheStore: _EmptyCacheStore(),
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<MatchesViewModel>.value(
        value: vm,
        child: const MaterialApp(
          home: PendingResultsView(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);
    expect(find.byType(ShimmerSkeleton), findsOneWidget);

    await vm.load();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Sin partidos por jugar'), findsOneWidget);
  });

  testWidgets('AsyncStateView shows shimmer skeleton while loading',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AsyncStateView(
            status: ViewStatus.loading,
            skeletonPreset: SkeletonPreset.list,
            child: Text('OK'),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(ShimmerSkeleton), findsOneWidget);
    expect(find.text('OK'), findsNothing);
  });

  testWidgets('AsyncStateView empty CTA triggers callback', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AsyncStateView(
            status: ViewStatus.empty,
            emptyTitle: 'Sin torneos',
            emptyActionLabel: 'Explorar torneos',
            onEmptyAction: () => tapped = true,
            child: const Text('OK'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Explorar torneos'));
    expect(tapped, isTrue);
  });

  testWidgets('AsyncStateView shows error message and triggers retry',
      (tester) async {
    var retried = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AsyncStateView(
            status: ViewStatus.error,
            errorMessage: 'Error temporal',
            onRetry: () => retried = true,
            child: const Text('OK'),
          ),
        ),
      ),
    );

    expect(find.text('Error temporal'), findsOneWidget);
    await tester.tap(find.text('Reintentar'));
    expect(retried, isTrue);
  });

  testWidgets('CacheBanner and OfflineGuard warn clearly when offline',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: <Widget>[
              CacheBanner(
                isFromCache: true,
                isOnline: false,
                cachedAt: DateTime(2026, 12, 30, 9, 5),
              ),
              const OfflineGuard(
                isOnline: false,
                child: ElevatedButton(
                  onPressed: null,
                  child: Text('Guardar'),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.textContaining('Sin conexión'), findsOneWidget);
    expect(find.textContaining('09:05'), findsOneWidget);
    expect(find.textContaining('Necesitas conexión'), findsOneWidget);
  });

  testWidgets('NotificationsSettingsView toggles preferences and sends test',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final gateway = _TestNotificationGateway();
    final vm = NotificationsViewModel(
      gateway: gateway,
      repository: NotificationsRepository(prefs: prefs),
    );
    await vm.initialize(onNavigate: (_) {});

    for (final theme in <ThemeData>[AppTheme.light(), AppTheme.dark()]) {
      await tester.pumpWidget(
        ChangeNotifierProvider<NotificationsViewModel>.value(
          value: vm,
          child: MaterialApp(
            theme: theme,
            home: const NotificationsSettingsView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Notificaciones'), findsOneWidget);
      expect(find.text('Recordatorios de partidos'), findsOneWidget);
      expect(find.text('30 min'), findsOneWidget);
      expect(find.text('1 h'), findsOneWidget);
      expect(find.text('2 h'), findsOneWidget);
    }

    await tester.tap(find.text('30 min'));
    await tester.pumpAndSettle();
    expect(vm.preferences.matchReminderMinutesBefore, 30);

    final testButton = find.text('Enviar notificación de prueba');
    await tester.scrollUntilVisible(
      testButton,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(testButton);
    await tester.pumpAndSettle();
    await tester.tap(testButton);
    await tester.pumpAndSettle();
    expect(gateway.sentCount, 1);
  });
}
