import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/views/login_view.dart';
import '../../features/directory/presentation/views/directory_view.dart';
import '../../features/finances/presentation/views/account_view.dart';
import '../../features/matches/presentation/views/pending_results_view.dart';
import '../../features/profile/presentation/views/profile_view.dart';
import '../../features/tournaments/presentation/views/tournaments_view.dart';
import '../widgets/main_shell_view.dart';

/// Named route paths aligned with `front-tamanaco` (`/portal/*` and `/auth/*`).
final class AppRoutes {
  const AppRoutes._();

  static const String login = '/auth/login';
  static const String tournaments = '/portal/tournaments';
  static const String pendingResults = '/portal/pending-results';
  static const String directory = '/portal/players';
  static const String account = '/portal/account';
  static const String profile = '/portal/profile';
}

GoRouter createAppRouter({
  String initialLocation = AppRoutes.tournaments,
  Listenable? refreshListenable,
  GoRouterRedirect? redirect,
}) {
  return GoRouter(
    initialLocation: initialLocation,
    refreshListenable: refreshListenable,
    redirect: redirect,
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginView(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainShellView(navigationShell: navigationShell);
        },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.tournaments,
                builder: (context, state) => const TournamentsView(),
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
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.account,
                builder: (context, state) => const AccountView(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.profile,
                builder: (context, state) => const ProfileView(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
