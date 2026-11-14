// OWNER: Member 4. Settings routes: /settings and /onboarding.
import 'package:go_router/go_router.dart';

import 'onboarding_page.dart';
import 'settings_page.dart';

final List<RouteBase> settingsRoutes = [
  GoRoute(path: '/settings', builder: (c, s) => const SettingsPage()),
  GoRoute(path: '/onboarding', builder: (c, s) => const OnboardingPage()),
];
