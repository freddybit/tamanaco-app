import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'core/network/connectivity_service.dart';
import 'core/network/dio_client.dart';
import 'core/storage/local_cache_store.dart';
import 'core/storage/secure_token_store.dart';
import 'features/auth/data/repositories/auth_repository.dart';
import 'features/auth/data/services/auth_remote_service.dart';
import 'features/auth/presentation/view_models/auth_view_model.dart';
import 'features/directory/data/repositories/directory_repository.dart';
import 'features/directory/data/services/directory_remote_service.dart';
import 'features/directory/presentation/view_models/directory_view_model.dart';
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

  late final AuthViewModel authViewModel;
  late final ProfileViewModel profileViewModel;

  final dioClient = DioClient(
    tokenStore: tokenStore,
    onUnauthorized: () {
      profileViewModel.clear();
      authViewModel.handleUnauthorized();
    },
  );
  final authRepository = AuthRepository(
    remoteService: AuthRemoteService(dio: dioClient.dio),
    tokenStore: tokenStore,
    cacheStore: cacheStore,
  );
  authViewModel = AuthViewModel(repository: authRepository)..restoreSession();

  final profileRepository = ProfileRepository(
    remoteService: ProfileRemoteService(dio: dioClient.dio),
    cacheStore: cacheStore,
  );
  profileViewModel = ProfileViewModel(repository: profileRepository);

  final directoryRepository = DirectoryRepository(
    remoteService: DirectoryRemoteService(dio: dioClient.dio),
    cacheStore: cacheStore,
  );
  final directoryViewModel = DirectoryViewModel(repository: directoryRepository);

  final tournamentsRepository = TournamentsRepository(
    remoteService: TournamentsRemoteService(dio: dioClient.dio),
    cacheStore: cacheStore,
  );
  final tournamentsViewModel =
      TournamentsViewModel(repository: tournamentsRepository);

  runApp(
    MultiProvider(
      providers: [
        Provider<TokenStore>.value(value: tokenStore),
        Provider<LocalCacheStore>.value(value: cacheStore),
        Provider<DioClient>.value(value: dioClient),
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
      ],
      child: const TamanacoApp(),
    ),
  );
}
