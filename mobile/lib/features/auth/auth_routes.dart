// OWNER: Member 4. Auth routes.
import 'package:go_router/go_router.dart';

import 'auth_page.dart';

final List<RouteBase> authRoutes = [
  GoRoute(path: '/login', builder: (c, s) => const AuthPage()),
];
