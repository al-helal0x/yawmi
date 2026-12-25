// OWNER: Member 4. Route: /quran/today
import 'package:go_router/go_router.dart';
import 'quran_ward_page.dart';

final List<RouteBase> quranWardRoutes = [
  GoRoute(path: '/quran/today', builder: (c, s) => const QuranWardPage()),
];
