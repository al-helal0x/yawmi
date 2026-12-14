// OWNER: Member 4. Small pure helpers over the blocks of a day (no Flutter imports).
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
