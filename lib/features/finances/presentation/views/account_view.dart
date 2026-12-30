import 'package:flutter/material.dart';

import '../../../../core/widgets/stage_placeholder_view.dart';

class AccountView extends StatelessWidget {
  const AccountView({super.key});

  @override
  Widget build(BuildContext context) {
    return const StagePlaceholderView(
      title: 'Mi Estado de Cuenta',
      subtitle: 'Consulta estrictamente de solo lectura (sin pagos, cargos ni PDF).',
      icon: Icons.account_balance_wallet_outlined,
      stageLabel: 'Etapa 7 — Estado de Cuenta',
    );
  }
}
