import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'core/network/connectivity_service.dart';
import 'core/network/dio_client.dart';
import 'core/storage/local_cache_store.dart';
import 'core/storage/secure_token_store.dart';
import 'core/theme/theme_controller.dart';
import 'core/widgets/async_state_view.dart';
import 'features/auth/data/repositories/auth_repository.dart';
import 'features/auth/data/services/auth_remote_service.dart';
import 'features/auth/presentation/view_models/auth_view_model.dart';
import 'features/directory/data/repositories/directory_repository.dart';
import 'features/directory/data/services/directory_remote_service.dart';
import 'features/directory/presentation/view_models/directory_view_model.dart';
import 'features/finances/data/repositories/finances_repository.dart';
import 'features/finances/data/services/finances_remote_service.dart';
import 'features/finances/presentation/view_models/finances_view_model.dart';
import 'features/matches/data/repositories/matches_repository.dart';
import 'features/matches/data/services/matches_remote_service.dart';
import 'features/matches/presentation/view_models/matches_view_model.dart';
import 'features/notifications/data/repositories/notifications_repository.dart';
import 'features/notifications/data/services/local_notification_service.dart';
import 'features/notifications/data/services/push_notification_service.dart';
import 'features/notifications/presentation/view_models/notifications_view_model.dart';
import 'features/profile/data/repositories/profile_repository.dart';
import 'features/profile/data/services/profile_remote_service.dart';
import 'features/profile/presentation/view_models/profile_view_model.dart';
import 'features/tournaments/data/repositories/tournaments_repository.dart';
import 'features/tournaments/data/services/tournaments_remote_service.dart';
import 'features/tournaments/presentation/view_models/tournaments_view_model.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final tokenStore = SecureTokenStore();
  final cacheStore = SharedPrefsCacheStore();
  final connectivityService = ConnectivityService();
  final themeController = ThemeController()..load();

  late final AuthViewModel authViewModel;
  late final ProfileViewModel profileViewModel;
  late final MatchesViewModel matchesViewModel;
  late final FinancesViewModel financesViewModel;
  late final NotificationsViewModel notificationsViewModel;

  final dioClient = DioClient(
    tokenStore: tokenStore,
    onUnauthorized: () {
      notificationsViewModel.handleLogout();
      profileViewModel.clear();
      matchesViewModel.clear();
      financesViewModel.clear();
      authViewModel.handleUnauthorized();
    },
  );
  final authRepository = AuthRepository(
    remoteService: AuthRemoteService(dio: dioClient.dio),
    tokenStore: tokenStore,
    cacheStore: cacheStore,
  );
  authViewModel = AuthViewModel(
    repository: authRepository,
    onBeforeLogout: () => notificationsViewModel.prepareLogout(),
  );

  profileViewModel = ProfileViewModel(
    repository: ProfileRepository(
      remoteService: ProfileRemoteService(dio: dioClient.dio),
      cacheStore: cacheStore,
    ),
  );
  final directoryViewModel = DirectoryViewModel(
    repository: DirectoryRepository(
      remoteService: DirectoryRemoteService(dio: dioClient.dio),
      cacheStore: cacheStore,
    ),
  );
  final tournamentsViewModel = TournamentsViewModel(
    repository: TournamentsRepository(
      remoteService: TournamentsRemoteService(dio: dioClient.dio),
      cacheStore: cacheStore,
    ),
  );
  matchesViewModel = MatchesViewModel(
    repository: MatchesRepository(
      remoteService: MatchesRemoteService(dio: dioClient.dio),
      cacheStore: cacheStore,
    ),
  );
  financesViewModel = FinancesViewModel(
    repository: FinancesRepository(
      remoteService: FinancesRemoteService(dio: dioClient.dio),
      cacheStore: cacheStore,
    ),
  );
  final localNotificationGateway = FlutterLocalNotificationGateway();
  final notificationsRepository = NotificationsRepository();
  final pushNotificationService = PushNotificationService(
    remoteClient: DioPushDeviceRemoteClient(dio: dioClient.dio),
    localGateway: localNotificationGateway,
    repository: notificationsRepository,
    preferencesReader: () => notificationsViewModel.preferences,
  );
  notificationsViewModel = NotificationsViewModel(
    gateway: localNotificationGateway,
    repository: notificationsRepository,
    pushService: pushNotificationService,
  );

  // Sync local reminders and anti-spam delta alerts whenever data finishes loading.
  matchesViewModel.addListener(() {
    if (authViewModel.isAuthenticated &&
        matchesViewModel.status != ViewStatus.loading &&
        matchesViewModel.status != ViewStatus.error &&
        !matchesViewModel.isMutating) {
      notificationsViewModel.syncMatchesAndResults(
        pendingResults: matchesViewModel.payload,
        upcomingMatches: matchesViewModel.upcomingMatches,
      );
    }
  });
  tournamentsViewModel.addListener(() {
    if (authViewModel.isAuthenticated &&
        tournamentsViewModel.myTournaments.isNotEmpty) {
      notificationsViewModel.syncMyTournaments(
        tournamentsViewModel.myTournaments,
      );
    }
  });
  financesViewModel.addListener(() {
    if (authViewModel.isAuthenticated && financesViewModel.account != null) {
      notificationsViewModel.syncAccount(financesViewModel.account!);
    }
  });

  // Automatically refresh the live pending badge after login / session restore
  // and clear user-scoped ViewModels + scheduled notifications on logout.
  AuthStatus? lastAuthStatus;
  authViewModel.addListener(() {
    final current = authViewModel.status;
    if (current == AuthStatus.authenticated &&
        lastAuthStatus != AuthStatus.authenticated) {
      matchesViewModel.load();
      notificationsViewModel.onUserAuthenticated();
    } else if (current == AuthStatus.unauthenticated &&
        lastAuthStatus == AuthStatus.authenticated) {
      notificationsViewModel.handleLogout();
      profileViewModel.clear();
      matchesViewModel.clear();
      financesViewModel.clear();
    }
    lastAuthStatus = current;
  });
  authViewModel.restoreSession();

  runApp(
    MultiProvider(
      providers: [
        Provider<TokenStore>.value(value: tokenStore),
        Provider<LocalCacheStore>.value(value: cacheStore),
        Provider<DioClient>.value(value: dioClient),
        ChangeNotifierProvider<ThemeController>.value(value: themeController),
        ChangeNotifierProvider<ConnectivityService>.value(
          value: connectivityService,
        ),
        ChangeNotifierProvider<AuthViewModel>.value(value: authViewModel),
        ChangeNotifierProvider<ProfileViewModel>.value(value: profileViewModel),
        ChangeNotifierProvider<DirectoryViewModel>.value(
          value: directoryViewModel,
        ),
        ChangeNotifierProvider<TournamentsViewModel>.value(
          value: tournamentsViewModel,
        ),
        ChangeNotifierProvider<MatchesViewModel>.value(value: matchesViewModel),
        ChangeNotifierProvider<FinancesViewModel>.value(
          value: financesViewModel,
        ),
        ChangeNotifierProvider<NotificationsViewModel>.value(
          value: notificationsViewModel,
        ),
      ],
      child: const TamanacoApp(),
    ),
  );
}
