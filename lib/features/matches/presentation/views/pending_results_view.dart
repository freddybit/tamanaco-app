import 'package:flutter/material.dart';

import '../../../../core/widgets/stage_placeholder_view.dart';

class PendingResultsView extends StatelessWidget {
  const PendingResultsView({super.key});

  @override
  Widget build(BuildContext context) {
    return const StagePlaceholderView(
      title: 'Resultados pendientes',
      subtitle: 'Autorregistro, doble confirmación, disputas y flyers 9:16 propios.',
      icon: Icons.check_circle_outline,
      stageLabel: 'Etapas 5–6 — Resultados y Flyers',
    );
  }
}
