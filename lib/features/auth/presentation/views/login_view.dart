import 'package:flutter/material.dart';

import '../../../../core/widgets/stage_placeholder_view.dart';

class LoginView extends StatelessWidget {
  const LoginView({super.key});

  @override
  Widget build(BuildContext context) {
    return const StagePlaceholderView(
      title: 'Iniciar sesión',
      subtitle: 'Autenticación JWT de jugador (POST /auth/login).',
      icon: Icons.lock_outline,
      stageLabel: 'Etapa 1 — Auth',
    );
  }
}
