import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamanaco_app/app.dart';
import 'package:tamanaco_app/core/widgets/async_state_view.dart';
import 'package:tamanaco_app/core/widgets/cache_banner.dart';
import 'package:tamanaco_app/core/widgets/offline_guard.dart';

void main() {
  testWidgets('renders 5-tab player shell and switches tabs cleanly', (tester) async {
    await tester.pumpWidget(const TamanacoApp());
    await tester.pumpAndSettle();

    expect(find.text('Torneos'), findsWidgets);
    expect(find.text('Pendientes'), findsOneWidget);
    expect(find.text('Directorio'), findsOneWidget);
    expect(find.text('Cuenta'), findsOneWidget);
    expect(find.text('Perfil'), findsOneWidget);

    await tester.tap(find.text('Cuenta'));
    await tester.pumpAndSettle();
    expect(find.text('Mi Estado de Cuenta'), findsWidgets);
  });

  testWidgets('AsyncStateView shows error message and triggers retry', (tester) async {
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

  testWidgets('CacheBanner and OfflineGuard warn clearly when offline', (tester) async {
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
