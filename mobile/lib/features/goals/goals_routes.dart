// OWNER: Member 5. Route: /goals
import 'package:go_router/go_router.dart';
import 'goals_page.dart';

final List<RouteBase> goalsRoutes = [
  GoRoute(path: '/goals', builder: (c, s) => GoalsPage(openNew: s.uri.queryParameters['new'] == '1')),
];
