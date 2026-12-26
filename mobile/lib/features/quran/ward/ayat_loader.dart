// OWNER: Member 4. The text of a segment comes from the reader (Member 5); a provider so that tests use a dummy text.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../reader/quran_text.dart';

typedef AyatLoader = Future<List<String>> Function(int surah, int from, int to);

final ayatLoaderProvider = Provider<AyatLoader>((ref) => loadAyat);
