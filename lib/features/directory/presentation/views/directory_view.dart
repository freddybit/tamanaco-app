import 'package:flutter/material.dart';

import '../../../../core/widgets/stage_placeholder_view.dart';

class DirectoryView extends StatelessWidget {
  const DirectoryView({super.key});

  @override
  Widget build(BuildContext context) {
    return const StagePlaceholderView(
      title: 'Directorio',
      subtitle: 'Directorio público de jugadores en modo solo lectura.',
      icon: Icons.groups_outlined,
      stageLabel: 'Etapa 3 — Directorio',
    );
  }
}
