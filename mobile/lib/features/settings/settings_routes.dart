// OWNER: Member 4. Settings routes: /settings, /settings/<group> and /onboarding.
import 'package:go_router/go_router.dart';

import 'onboarding_page.dart';
import 'settings_group_pages.dart';
import 'settings_groups.dart';
import 'settings_page.dart';
import 'sync_status_page.dart';

final List<RouteBase> settingsRoutes = [
  GoRoute(path: '/settings', builder: (c, s) => const SettingsPage()),
  for (final g in SettingsGroup.values) GoRoute(path: g.path, builder: (c, s) => SettingsGroupPage(group: g)),
  GoRoute(path: '/settings/sync-status', builder: (c, s) => const SyncStatusPage()),
  GoRoute(path: '/onboarding', builder: (c, s) => const OnboardingPage()),
];
