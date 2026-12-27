import 'package:go_router/go_router.dart';
import 'package:shieldx/core/widgets/app_snack_bar.dart';
import 'package:shieldx/features/generator/presentation/pages/generator_page.dart';
import 'package:shieldx/features/health/presentation/pages/password_health_page.dart';
import 'package:shieldx/features/settings/presentation/pages/settings_page.dart';
import 'package:shieldx/features/totp/presentation/pages/totp_page.dart';
import 'package:shieldx/features/shell/presentation/pages/app_shell_page.dart';
import 'package:shieldx/features/vault/presentation/pages/entries_page.dart';
import 'package:shieldx/features/vault/presentation/pages/vault_gate_page.dart';

abstract final class AppRoutes {
  static const gate = '/';
  static const vault = '/vault';
  static const generator = '/generator';
  static const totp = '/totp';
  static const settings = '/settings';
  static const health = '/health';
}

GoRouter createAppRouter() {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AppRoutes.gate,
    routes: [
      GoRoute(
        path: AppRoutes.gate,
        builder: (context, state) => const VaultGatePage(),
      ),
      GoRoute(
        path: AppRoutes.health,
        builder: (context, state) => const PasswordHealthPage(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShellPage(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.vault,
                builder: (context, state) => const EntriesPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.generator,
                builder: (context, state) => const GeneratorPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.totp,
                builder: (context, state) => const TotpPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.settings,
                builder: (context, state) => const SettingsPage(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
