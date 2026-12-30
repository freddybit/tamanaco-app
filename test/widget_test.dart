import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tamanaco_app/app.dart';
import 'package:tamanaco_app/core/theme/theme_controller.dart';
import 'package:tamanaco_app/core/widgets/async_state_view.dart';
import 'package:tamanaco_app/core/widgets/cache_banner.dart';
import 'package:tamanaco_app/core/widgets/offline_guard.dart';
import 'package:tamanaco_app/core/widgets/shimmer_skeleton.dart';

void main() {
  testWidgets('renders 4-tab player shell in light mode without Cuenta tab',
      (tester) async {
    await tester.pumpWidget(const TamanacoApp());
    await tester.pumpAndSettle();

    expect(find.byType(NavigationDestination), findsNWidgets(4));
    expect(find.text('Torneos'), findsWidgets);
    expect(find.text('Partidos'), findsOneWidget);
    expect(find.text('Directorio'), findsOneWidget);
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
    expect(find.text('Oscuro'), findsOneWidget);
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
}
