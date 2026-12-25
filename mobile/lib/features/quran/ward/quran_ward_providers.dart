// OWNER: Member 4. Riverpod providers of the daily ward. Everything is read from the local repos (works offline).
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/models/models.dart';
import '../../../shared/repo.dart';
import '../../../shared/time_utils.dart';
import '../../settings/settings_providers.dart';
import 'quran_ward_logic.dart';

final quranSegmentsProvider = StreamProvider<List<QuranSegmentRow>>((ref) => repoOf<QuranSegmentRow>().watch());

final quranTestsProvider = StreamProvider<List<QuranTestRow>>((ref) => repoOf<QuranTestRow>().watch());

/// The ward of a local day. The value is null while the feature is off (`user_settings.quran` is null).
final quranWardProvider = Provider.autoDispose.family<AsyncValue<WardDay?>, String>((ref, today) {
  final stored = ref.watch(userSettingsProvider);
  if (!stored.hasValue) {
    return stored.hasError ? AsyncValue.error(stored.error!, stored.stackTrace!) : const AsyncValue.loading();
  }
  final settings = stored.value?.quran;
  if (settings == null) return const AsyncValue.data(null);

  final segments = ref.watch(quranSegmentsProvider);
  final tests = ref.watch(quranTestsProvider);
  for (final v in [segments, tests]) {
    if (v.hasError && !v.hasValue) return AsyncValue.error(v.error!, v.stackTrace!);
    if (!v.hasValue) return const AsyncValue.loading();
  }
  return AsyncValue.data(buildWardDay(segments.requireValue, tests.requireValue, settings, today));
});

/// Rebuilds the widget when the app comes back, so that "today" follows the calendar.
mixin QuranTodayState<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  late final AppLifecycleListener _lifecycle;

  String get today => toIsoDate(DateTime.now());

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }
}
