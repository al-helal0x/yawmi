// OWNER: Member 5. Route: /journal
import 'package:go_router/go_router.dart';
import 'journal_page.dart';

final List<RouteBase> journalRoutes = [
  GoRoute(path: '/journal', builder: (c, s) => JournalPage(openNew: s.uri.queryParameters['new'] == '1')),
];
