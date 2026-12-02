// OWNER: Member 5. Route: /sleep
import 'package:go_router/go_router.dart';
import 'sleep_page.dart';

final List<RouteBase> sleepRoutes = [
  GoRoute(path: '/sleep', builder: (c, s) => const SleepPage()),
];
