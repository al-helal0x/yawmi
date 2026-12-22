// OWNER: Member 4. Small pure helpers over the blocks of a day (no Flutter imports).
import '../../core/prayer/prayer_logic.dart' show isFallbackPrayer;
import '../../shared/engine_types.dart';
import '../../shared/models/models.dart';
import 'engine/prayer_blocks.dart';

/// Block counter of the day / week screens: generated prayer blocks are not counted (contract §8.3).
int countedBlocks(Iterable<ResolvedBlock> blocks) => blocks.where((b) => b is! GeneratedPrayerBlock).length;

/// `routine.margin_min` of a block's routine (null = use the settings' trip margin). Shared by the ledger and the
/// now-and-next card so both see the same margins.
int? Function(ResolvedBlock block) routineMarginOf(Iterable<Routine> routines) {
  final byId = {for (final r in routines) r.id: r.marginMin};
  return (b) => b.routineId == null ? null : byId[b.routineId];
}

/// The settings a day is computed with. When that day's prayer times are only the built-in approximation (the fetch
/// failed and nothing is cached), NO prayer blocks are generated: nothing is extrapolated (contract phase4_field §7).
UserSettings settingsForPrayerDay(UserSettings s, PrayerDay day) => isFallbackPrayer(day) && s.prayerSettings != null ? s.copyWithJson({'prayer_settings': null}) : s;
