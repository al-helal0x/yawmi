// OWNER: Member 5. Routes: /quran, /quran/surah/:n and /quran/read
import 'package:go_router/go_router.dart';
import '../reader/quran_reader_routes.dart';
import 'quran_library_page.dart';
import 'quran_surah_page.dart';

final List<RouteBase> quranLibraryRoutes = [
  GoRoute(path: '/quran', builder: (c, s) => const QuranLibraryPage()),
  GoRoute(
    path: '/quran/surah/:n',
    builder: (c, s) => QuranSurahPage(surah: int.tryParse(s.pathParameters['n'] ?? '')),
  ),
  ...quranReaderRoutes,
];
