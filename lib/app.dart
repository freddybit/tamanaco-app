import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

class TamanacoApp extends StatefulWidget {
  const TamanacoApp({super.key, this.router});

  final GoRouter? router;

  @override
  State<TamanacoApp> createState() => _TamanacoAppState();
}

class _TamanacoAppState extends State<TamanacoApp> {
  late final GoRouter _router = widget.router ?? createAppRouter();

  @override
  void dispose() {
    if (widget.router == null) {
      _router.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Tamanaco Tennis',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      routerConfig: _router,
    );
  }
}
