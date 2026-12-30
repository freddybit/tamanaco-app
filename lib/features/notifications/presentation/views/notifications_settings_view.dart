import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/tamanaco_app_bar.dart';
import '../../../matches/presentation/view_models/matches_view_model.dart';
import '../../../tournaments/presentation/view_models/tournaments_view_model.dart';
import '../../domain/models/notification_models.dart';
import '../view_models/notifications_view_model.dart';

/// Preferences screen for Phase 1 local notifications: match reminders (24 h +
/// configurable lead time), sync delta alerts, permission prompt, and test send.
class NotificationsSettingsView extends StatelessWidget {
  const NotificationsSettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<NotificationsViewModel?>();
    final isDark = AppTheme.isDark(context);
    final scheme = Theme.of(context).colorScheme;

    if (vm == null) {
      return Scaffold(
        appBar: const TamanacoAppBar(
          title: 'Notificaciones',
          subtitle: 'Recordatorios y avisos locales',
        ),
        body: Center(
          child: Text(
            'Notificaciones no disponibles.',
            style: TextStyle(color: AppTheme.textMuted(context)),
          ),
        ),
      );
    }

    final prefs = vm.preferences;

    void apply(NotificationPreferences nextPrefs) {
      HapticFeedback.selectionClick();
      final matchesVm = context.read<MatchesViewModel?>();
      final toursVm = context.read<TournamentsViewModel?>();
      vm.updatePreferences(
        nextPrefs,
        upcomingMatches: matchesVm?.upcomingMatches,
        myTournaments: toursVm?.myTournaments,
      );
    }

    return Scaffold(
      appBar: const TamanacoAppBar(
        title: 'Notificaciones',
        subtitle: 'Recordatorios y avisos locales',
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            if (vm.permissionGranted == false) ...<Widget>[
              Card(
                color: isDark
                    ? AppTheme.darkWarningSoft
                    : AppTheme.brandWarningSoft,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: (isDark
                            ? AppTheme.darkWarning
                            : AppTheme.brandWarning)
                        .withValues(alpha: 0.4),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Icon(
                            Icons.notifications_off_outlined,
                            color: isDark
                                ? AppTheme.darkWarning
                                : AppTheme.brandWarning,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Permisos desactivados',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: isDark
                                    ? AppTheme.darkWarning
                                    : AppTheme.brandWarning,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Activa los permisos del sistema para recibir avisos antes de tus partidos y cambios en resultados.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textPrimary(context),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton.icon(
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          vm.requestPermissions();
                        },
                        icon: const Icon(Icons.notifications_active_outlined,
                            size: 18),
                        label: const Text('Activar permisos del dispositivo'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.alarm_on_outlined,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Estado local',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppTheme.headingColor(context),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${vm.scheduledRemindersCount} recordatorios programados en este dispositivo',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.textMuted(context),
                            ).tabular,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Agenda en cancha',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppTheme.textMuted(context),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: <Widget>[
                  SwitchListTile(
                    value: prefs.matchReminders,
                    onChanged: (v) => apply(prefs.copyWith(matchReminders: v)),
                    secondary: Icon(
                      Icons.sports_tennis_outlined,
                      color: scheme.primary,
                    ),
                    title: const Text(
                      'Recordatorios de partidos',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text(
                      'Avisos previos a tu hora de juego y nuevos cruces.',
                    ),
                  ),
                  if (prefs.matchReminders) ...<Widget>[
                    const Divider(height: 1),
                    SwitchListTile(
                      value: prefs.matchReminder24h,
                      onChanged: (v) =>
                          apply(prefs.copyWith(matchReminder24h: v)),
                      title: const Text('Aviso 24 horas antes'),
                      subtitle: const Text(
                        'Te recuerda el rival y la cancha el día anterior.',
                      ),
                    ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Aviso previo a cancha',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary(context),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: SegmentedButton<int>(
                              segments: const <ButtonSegment<int>>[
                                ButtonSegment(
                                  value: 30,
                                  label: Text('30 min'),
                                ),
                                ButtonSegment(
                                  value: 60,
                                  label: Text('1 h'),
                                ),
                                ButtonSegment(
                                  value: 120,
                                  label: Text('2 h'),
                                ),
                              ],
                              selected: <int>{prefs.matchReminderMinutesBefore},
                              onSelectionChanged: (selected) => apply(
                                prefs.copyWith(
                                  matchReminderMinutesBefore: selected.first,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Avisos al sincronizar',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppTheme.textMuted(context),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: <Widget>[
                  SwitchListTile(
                    value: prefs.matchResults,
                    onChanged: (v) => apply(prefs.copyWith(matchResults: v)),
                    secondary: Icon(
                      Icons.fact_check_outlined,
                      color: scheme.primary,
                    ),
                    title: const Text(
                      'Resultados y disputas',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text(
                      'Cuando aparece un marcador por confirmar o en disputa.',
                    ),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    value: prefs.tournamentStart,
                    onChanged: (v) => apply(prefs.copyWith(tournamentStart: v)),
                    secondary: Icon(
                      Icons.emoji_events_outlined,
                      color: scheme.primary,
                    ),
                    title: const Text(
                      'Inicio de torneos inscritos',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text(
                      'Recordatorio a las 9:00 AM el día que inicia el torneo.',
                    ),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    value: prefs.accountAlerts,
                    onChanged: (v) => apply(prefs.copyWith(accountAlerts: v)),
                    secondary: Icon(
                      Icons.account_balance_wallet_outlined,
                      color: scheme.primary,
                    ),
                    title: const Text(
                      'Estado de cuenta',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text(
                      'Nuevos cargos pendientes o cambio a estado moroso.',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: vm.isTesting
                  ? null
                  : () async {
                      HapticFeedback.mediumImpact();
                      final messenger = ScaffoldMessenger.of(context);
                      final ok = await vm.sendTestNotification();
                      if (!context.mounted) return;
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? 'Notificación de prueba enviada.'
                                : 'Activa los permisos de notificación en los ajustes del teléfono.',
                          ),
                        ),
                      );
                    },
              icon: const Icon(Icons.notifications_active_outlined, size: 18),
              label: const Text('Enviar notificación de prueba'),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.subtleSurface(context),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderColor(context)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.info_outline,
                    size: 18,
                    color: AppTheme.textMuted(context),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Los recordatorios de partidos y torneos funcionan incluso sin señal en cancha. '
                      'Las alertas instantáneas con la app cerrada (Push remoto con FCM) forman parte de la Fase 2.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textMuted(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
