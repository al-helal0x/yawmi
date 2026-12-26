// OWNER: Member 5. Route: /quran/read (optional ?page=1..604). Added to the app through quranLibraryRoutes,
// because the router file belongs to the manager.
import 'package:go_router/go_router.dart';
import 'quran_reader_page.dart';

final List<RouteBase> quranReaderRoutes = [
  GoRoute(
    path: '/quran/read',
    builder: (c, s) => QuranReaderPage(initialPage: int.tryParse(s.uri.queryParameters['page'] ?? '')),
  ),
];
