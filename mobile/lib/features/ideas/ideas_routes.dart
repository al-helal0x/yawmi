// OWNER: Member 5. Routes: /ideas, /ideas/:id
import 'package:go_router/go_router.dart';
import 'idea_detail_page.dart';
import 'ideas_page.dart';

final List<RouteBase> ideasRoutes = [
  GoRoute(path: '/ideas', builder: (c, s) => const IdeasPage()),
  GoRoute(path: '/ideas/:id', builder: (c, s) => IdeaDetailPage(id: s.pathParameters['id']!)),
];
