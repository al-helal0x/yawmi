// OWNER: Member 4. Route: /quran/today[?surah=N]
import 'package:flutter/foundation.dart' show ValueKey;
import 'package:go_router/go_router.dart';
import 'quran_ward_page.dart';

final List<RouteBase> quranWardRoutes = [
  GoRoute(
    path: '/quran/today',
    builder: (c, s) {
      final n = int.tryParse(s.uri.queryParameters['surah'] ?? '');
      final surah = n != null && n >= 1 && n <= 114 ? n : null;
      return QuranWardPage(key: ValueKey(surah), surah: surah); // another surah = a new session
    },
  ),
];
