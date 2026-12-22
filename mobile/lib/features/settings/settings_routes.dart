// OWNER: Member 4. Settings routes: /settings and /onboarding.
import 'package:go_router/go_router.dart';

import 'onboarding_page.dart';
import 'settings_page.dart';
import 'sync_status_page.dart';

final List<RouteBase> settingsRoutes = [
  GoRoute(path: '/settings', builder: (c, s) => const SettingsPage()),
  GoRoute(path: '/settings/sync-status', builder: (c, s) => const SyncStatusPage()),
  GoRoute(path: '/onboarding', builder: (c, s) => const OnboardingPage()),
];
