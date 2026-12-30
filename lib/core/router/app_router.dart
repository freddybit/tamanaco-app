import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../features/auth/presentation/view_models/auth_view_model.dart';
import '../../features/auth/presentation/views/login_view.dart';
import '../../features/auth/presentation/views/splash_view.dart';
import '../../features/directory/domain/models/directory_player.dart';
import '../../features/directory/presentation/views/directory_player_detail_view.dart';
import '../../features/directory/presentation/views/directory_view.dart';
import '../../features/finances/presentation/views/account_view.dart';
import '../../features/matches/presentation/view_models/matches_view_model.dart';
import '../../features/matches/presentation/views/pending_results_view.dart';
import '../../features/notifications/presentation/views/notifications_settings_view.dart';
import '../../features/profile/presentation/views/profile_view.dart';
import '../../features/tournaments/domain/models/portal_tournament.dart';
import '../../features/tournaments/presentation/views/tournament_detail_view.dart';
import '../../features/tournaments/presentation/views/tournaments_view.dart';
import '../widgets/main_shell_view.dart';

/// Named route paths aligned with `front-tamanaco` (`/portal/*` and `/auth/*`).
final class AppRoutes {
  const AppRoutes._();

  static const String splash = '/splash';
  static const String login = '/auth/login';
  static const String tournaments = '/portal/tournaments';
  static const String pendingResults = '/portal/pending-results';
  static const String directory = '/portal/players';
  static const String profile = '/portal/profile';
  static const String account = '/portal/profile/account';
  static const String notifications = '/portal/profile/notifications';
}

GoRouter createAppRouter({
  AuthViewModel? authViewModel,
  String initialLocation = AppRoutes.tournaments,
}) {
  return GoRouter(
    initialLocation: authViewModel == null ? initialLocation : AppRoutes.splash,
    refreshListenable: authViewModel,
    redirect: authViewModel == null
        ? null
        : (context, state) {
            final loc = state.matchedLocation;
            final status = authViewModel.status;

            if (status == AuthStatus.initializing) {
              return loc == AppRoutes.splash ? null : AppRoutes.splash;
            }
            if (status == AuthStatus.unauthenticated) {
              return loc == AppRoutes.login ? null : AppRoutes.login;
            }
            if (loc == AppRoutes.login || loc == AppRoutes.splash) {
              return AppRoutes.tournaments;
            }
            return null;
          },
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashView(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginView(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          final pendingCount =
              context.watch<MatchesViewModel?>()?.totalActionable ?? 0;
          return MainShellView(
            navigationShell: navigationShell,
            pendingResultsCount: pendingCount,
          );
        },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.tournaments,
                builder: (context, state) => const TournamentsView(),
                routes: <RouteBase>[
                  GoRoute(
                    path: ':tourKey',
                    builder: (context, state) {
                      final tourKey =
                          int.tryParse(state.pathParameters['tourKey'] ?? '') ?? 0;
                      final extra = state.extra;
                      return TournamentDetailView(
                        tourKey: tourKey,
                        initialSummary:
                            extra is PortalTournamentSummary ? extra : null,
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.pendingResults,
                builder: (context, state) => const PendingResultsView(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.directory,
                builder: (context, state) => const DirectoryView(),
                routes: <RouteBase>[
                  GoRoute(
                    path: ':id',
                    builder: (context, state) {
                      final id =
                          int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
                      final extra = state.extra;
                      return DirectoryPlayerDetailView(
                        profileKey: id,
                        initialPlayer: extra is DirectoryPlayer ? extra : null,
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.profile,
                builder: (context, state) => const ProfileView(),
                routes: <RouteBase>[
                  GoRoute(
                    path: 'account',
                    builder: (context, state) => const AccountView(),
                  ),
                  GoRoute(
                    path: 'notifications',
                    builder: (context, state) =>
                        const NotificationsSettingsView(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
