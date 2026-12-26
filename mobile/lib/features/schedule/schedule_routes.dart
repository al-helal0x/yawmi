// OWNER: Member 4. Schedule routes: /today, /week, /routines.
import 'package:go_router/go_router.dart';

import 'routines_page.dart';
import 'today_page.dart';
import 'week_page.dart';

final List<RouteBase> scheduleRoutes = [
  GoRoute(path: '/today', builder: (c, s) => TodayPage(openNew: s.uri.queryParameters['new'] == '1')),
  GoRoute(path: '/week', builder: (c, s) => const WeekPage()),
  GoRoute(path: '/routines', builder: (c, s) => const RoutinesPage()),
];
