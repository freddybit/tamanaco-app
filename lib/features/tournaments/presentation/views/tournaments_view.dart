import 'package:flutter/material.dart';

import '../../../../core/widgets/stage_placeholder_view.dart';

class TournamentsView extends StatelessWidget {
  const TournamentsView({super.key});

  @override
  Widget build(BuildContext context) {
    return const StagePlaceholderView(
      title: 'Torneos',
      subtitle: 'Mis Torneos y Explorar Torneos con grupos, matriz, tabla y llaves.',
      icon: Icons.emoji_events_outlined,
      stageLabel: 'Etapa 4 — Torneos',
    );
  }
}
