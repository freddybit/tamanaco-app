import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tamanaco_app/app.dart';
import 'package:tamanaco_app/core/network/connectivity_service.dart';
import 'package:tamanaco_app/core/storage/local_cache_store.dart';
import 'package:tamanaco_app/core/storage/secure_token_store.dart';
import 'package:tamanaco_app/core/theme/app_theme.dart';
import 'package:tamanaco_app/core/theme/theme_controller.dart';
import 'package:tamanaco_app/core/widgets/async_state_view.dart';
import 'package:tamanaco_app/core/widgets/cache_banner.dart';
import 'package:tamanaco_app/core/widgets/offline_guard.dart';
import 'package:tamanaco_app/core/widgets/shimmer_skeleton.dart';
import 'package:tamanaco_app/features/auth/data/repositories/auth_repository.dart';
import 'package:tamanaco_app/features/auth/data/services/auth_remote_service.dart';
import 'package:tamanaco_app/features/auth/presentation/view_models/auth_view_model.dart';
import 'package:tamanaco_app/features/auth/presentation/views/login_view.dart';
import 'package:tamanaco_app/features/finances/data/repositories/finances_repository.dart';
import 'package:tamanaco_app/features/finances/data/services/finances_remote_service.dart';
import 'package:tamanaco_app/features/finances/domain/models/player_account.dart';
import 'package:tamanaco_app/features/finances/presentation/view_models/finances_view_model.dart';
import 'package:tamanaco_app/features/finances/presentation/views/account_view.dart';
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
import 'package:tamanaco_app/features/tournaments/data/repositories/tournaments_repository.dart';
import 'package:tamanaco_app/features/tournaments/data/services/tournaments_remote_service.dart';
import 'package:tamanaco_app/features/tournaments/domain/models/portal_tournament.dart';
import 'package:tamanaco_app/features/tournaments/presentation/view_models/tournaments_view_model.dart';
import 'package:tamanaco_app/features/tournaments/presentation/views/tournaments_view.dart';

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

final class _FakeTokenStore implements TokenStore {
  @override
  Future<void> clearToken() async {}

  @override
  Future<String?> readToken() async => null;

  @override
  Future<void> writeToken(String token) async {}
}

final class _FakeFinancesRemoteService extends FinancesRemoteService {
  _FakeFinancesRemoteService() : super(dio: Dio());

  @override
  Future<PlayerSelfAccount> getMyAccount({
    String? fromDate,
    String? toDate,
  }) async {
    return const PlayerSelfAccount(
      account: AccountSummary(
        accountKey: 1,
        accountNumber: '10042',
        statusAccount: 'ACTIVE',
        balance: -25.0,
        creditLimit: 50.0,
        availableCredit: 25.0,
        currency: 'USD',
      ),
      delinquencyStatus: 'Al día',
      totalPending: 25.0,
      charges: <AccountChargeItem>[],
      pendingCharges: <AccountChargeItem>[],
      completedCharges: <AccountChargeItem>[],
      payments: <AccountPaymentItem>[],
      movements: <AccountMovementItem>[],
    );
  }
}

final class _FakeTournamentsRemoteService extends TournamentsRemoteService {
  _FakeTournamentsRemoteService() : super(dio: Dio());

  @override
  Future<List<PortalTournamentSummary>> getMyTournaments() async =>
      const <PortalTournamentSummary>[];

  @override
  Future<List<PortalTournamentSummary>> getExploreTournaments() async =>
      const <PortalTournamentSummary>[
        PortalTournamentSummary(
          tourKey: 7,
          tourName: 'Open Tamanaco',
          status: 'OPEN',
          modality: 'SINGLES',
          participantsCount: 16,
          isEnrolled: false,
        ),
      ];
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

  testWidgets('AccountView hides all credit metrics and copy from players',
      (tester) async {
    final vm = FinancesViewModel(
      repository: FinancesRepository(
        remoteService: _FakeFinancesRemoteService(),
        cacheStore: _EmptyCacheStore(),
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<FinancesViewModel>.value(
        value: vm,
        child: const MaterialApp(
          home: AccountView(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Saldo Actual'), findsOneWidget);
    expect(find.text('Total Pendiente'), findsOneWidget);
    expect(find.text('Nro. de Cuenta'), findsOneWidget);
    expect(find.text('#10042 · USD'), findsOneWidget);

    expect(find.textContaining('Crédito'), findsNothing);
    expect(find.textContaining('crédito'), findsNothing);
    expect(find.text('Uso de crédito'), findsNothing);
  });

  testWidgets('TournamentsView renders swipeable TabBarView in app bar',
      (tester) async {
    final vm = TournamentsViewModel(
      repository: TournamentsRepository(
        remoteService: _FakeTournamentsRemoteService(),
        cacheStore: _EmptyCacheStore(),
      ),
    );
    await vm.load();

    await tester.pumpWidget(
      ChangeNotifierProvider<TournamentsViewModel>.value(
        value: vm,
        child: const MaterialApp(
          home: TournamentsView(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TabBar), findsOneWidget);
    expect(find.byType(TabBarView), findsOneWidget);
    expect(find.byType(SegmentedButton<TournamentsTab>), findsNothing);
    expect(find.text('Mis Torneos'), findsOneWidget);
    expect(find.text('Explorar'), findsOneWidget);
    expect(find.text('Aún no estás inscrito en torneos'), findsOneWidget);

    await tester.fling(find.byType(TabBarView), const Offset(-400, 0), 1000);
    await tester.pumpAndSettle();

    expect(vm.activeTab, TournamentsTab.explore);
    expect(find.text('Open Tamanaco'), findsOneWidget);

    await tester.fling(find.byType(TabBarView), const Offset(400, 0), 1000);
    await tester.pumpAndSettle();

    expect(vm.activeTab, TournamentsTab.my);
    expect(find.text('Aún no estás inscrito en torneos'), findsOneWidget);
  });

  testWidgets('PendingResultsView renders swipeable TabBarView in app bar',
      (tester) async {
    final vm = MatchesViewModel(
      repository: MatchesRepository(
        remoteService: _EmptyMatchesRemoteService(),
        cacheStore: _EmptyCacheStore(),
      ),
    );
    await vm.load();

    await tester.pumpWidget(
      ChangeNotifierProvider<MatchesViewModel>.value(
        value: vm,
        child: const MaterialApp(
          home: PendingResultsView(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TabBar), findsOneWidget);
    expect(find.byType(TabBarView), findsOneWidget);
    expect(find.byType(SegmentedButton<MatchesTab>), findsNothing);
    expect(find.text('Sin partidos por jugar'), findsOneWidget);

    await tester.fling(find.byType(TabBarView), const Offset(-400, 0), 1000);
    await tester.pumpAndSettle();

    expect(vm.activeTab, MatchesTab.results);
    expect(find.text('Todo al día'), findsOneWidget);

    await tester.tap(find.text('Por jugar (0)'));
    await tester.pumpAndSettle();

    expect(vm.activeTab, MatchesTab.toPlay);
    expect(find.text('Sin partidos por jugar'), findsOneWidget);
  });

  testWidgets('LoginView renders enlarged Tamanaco logo at width 196',
      (tester) async {
    final authVm = AuthViewModel(
      repository: AuthRepository(
        remoteService: AuthRemoteService(dio: Dio()),
        tokenStore: _FakeTokenStore(),
        cacheStore: _EmptyCacheStore(),
      ),
    );
    final connectivity = ConnectivityService();
    addTearDown(connectivity.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthViewModel>.value(value: authVm),
          ChangeNotifierProvider<ConnectivityService>.value(
            value: connectivity,
          ),
        ],
        child: const MaterialApp(
          home: LoginView(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final logoFinder = find.byWidgetPredicate(
      (widget) =>
          widget is Image &&
          widget.image is AssetImage &&
          (widget.image as AssetImage).assetName ==
              'assets/images/tamanaco_logo.png',
    );
    expect(logoFinder, findsOneWidget);
    final logoWidget = tester.widget<Image>(logoFinder);
    expect(logoWidget.width, 196);
  });
}
