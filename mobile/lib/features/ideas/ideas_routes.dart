// OWNER: Member 5. Routes: /ideas, /ideas/:id, /tasks
import 'package:go_router/go_router.dart';
import 'idea_detail_page.dart';
import 'ideas_page.dart';
import 'tasks_page.dart';

final List<RouteBase> ideasRoutes = [
  GoRoute(path: '/ideas', builder: (c, s) => const IdeasPage()),
  GoRoute(path: '/ideas/:id', builder: (c, s) => IdeaDetailPage(id: s.pathParameters['id']!)),
  GoRoute(
    path: '/tasks',
    builder: (c, s) => TasksPage(openNew: s.uri.queryParameters['new'] == '1', newDate: s.uri.queryParameters['date']),
  ),
];
