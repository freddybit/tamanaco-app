import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/view_models/auth_view_model.dart';

class TamanacoApp extends StatefulWidget {
  const TamanacoApp({super.key, this.router});

  final GoRouter? router;

  @override
  State<TamanacoApp> createState() => _TamanacoAppState();
}

class _TamanacoAppState extends State<TamanacoApp> {
  GoRouter? _router;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.router == null && _router == null) {
      final authVm = context.read<AuthViewModel?>();
      _router = createAppRouter(authViewModel: authVm);
    }
  }

  @override
  void dispose() {
    if (widget.router == null) {
      _router?.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = widget.router ?? _router!;
    return MaterialApp.router(
      title: 'Tamanaco Tennis',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      routerConfig: router,
    );
  }
}
