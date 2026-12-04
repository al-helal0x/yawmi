// OWNER: Member 5. Route: /stats (mobile dashboard).
import 'package:go_router/go_router.dart';
import 'stats_page.dart';

final List<RouteBase> statsRoutes = [
  GoRoute(path: '/stats', builder: (c, s) => const StatsPage()),
];
