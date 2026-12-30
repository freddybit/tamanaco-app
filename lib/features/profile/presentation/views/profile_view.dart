import 'package:flutter/material.dart';

import '../../../../core/widgets/stage_placeholder_view.dart';

class ProfileView extends StatelessWidget {
  const ProfileView({super.key});

  @override
  Widget build(BuildContext context) {
    return const StagePlaceholderView(
      title: 'Mi Perfil',
      subtitle: 'Ficha deportiva, historial, rachas, correo, contraseña y baja lógica.',
      icon: Icons.person_outline,
      stageLabel: 'Etapa 2 — Perfil',
    );
  }
}
