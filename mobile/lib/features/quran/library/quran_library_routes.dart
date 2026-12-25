// OWNER: Member 5. Route: /quran
import 'package:go_router/go_router.dart';
import 'quran_library_page.dart';

final List<RouteBase> quranLibraryRoutes = [
  GoRoute(path: '/quran', builder: (c, s) => const QuranLibraryPage()),
];
