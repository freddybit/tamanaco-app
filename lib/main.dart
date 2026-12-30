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

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final tokenStore = SecureTokenStore();
  final cacheStore = SharedPrefsCacheStore();
  final connectivityService = ConnectivityService();

  late final AuthViewModel authViewModel;
  final dioClient = DioClient(
    tokenStore: tokenStore,
    onUnauthorized: () => authViewModel.handleUnauthorized(),
  );
  final authRemoteService = AuthRemoteService(dio: dioClient.dio);
  final authRepository = AuthRepository(
    remoteService: authRemoteService,
    tokenStore: tokenStore,
    cacheStore: cacheStore,
  );
  authViewModel = AuthViewModel(repository: authRepository)..restoreSession();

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
      ],
      child: const TamanacoApp(),
    ),
  );
}
