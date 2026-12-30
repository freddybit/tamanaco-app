import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'core/network/connectivity_service.dart';
import 'core/network/dio_client.dart';
import 'core/storage/local_cache_store.dart';
import 'core/storage/secure_token_store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(
    MultiProvider(
      providers: [
        Provider<TokenStore>(create: (_) => SecureTokenStore()),
        Provider<LocalCacheStore>(create: (_) => SharedPrefsCacheStore()),
        ChangeNotifierProvider<ConnectivityService>(
          create: (_) => ConnectivityService(),
        ),
        ProxyProvider<TokenStore, DioClient>(
          update: (_, tokenStore, previous) =>
              previous ?? DioClient(tokenStore: tokenStore),
        ),
      ],
      child: const TamanacoApp(),
    ),
  );
}
