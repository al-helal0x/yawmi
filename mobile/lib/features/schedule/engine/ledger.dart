// OWNER: Member 4. Phase 3 time ledger (contracts/phase3_routines.md §3 rule M + §5 rule A). Pure Dart.
//
// Every minute of the day window belongs to exactly ONE account: a block kind (`university`, `commute`, `prayer`...),
// `margin` (the buffer around trips), or the balancing account free time (gaps of kMinGapMin+ minutes) / crumbs (shorter gaps).
//   sum(accounts) + free + crumbs == window length   (always).
import '../../../shared/engine_types.dart';
import '../../../shared/enums.dart';
import '../../../shared/phase4.dart';

const int kLedgerMinGapMin = kMinGapMin;

/// Name of the margin account.
const String kMarginAccount = 'margin';

class LedgerResult {
  const LedgerResult({required this.accounts, required this.freeMin, required this.crumbsMin, required this.windowMin, required this.gaps});

  /// Minutes per account, keyed by block kind wire name or [kMarginAccount].
  final Map<String, int> accounts;
  final int freeMin;
  final int crumbsMin;
  final int windowMin;

  /// Free gaps (>= kMinGapMin) with the safety margin applied; margins are NOT free time.
  final List<Gap> gaps;

  int get accountsMin => accounts.values.fold(0, (a, b) => a + b);
  bool get balanced => accountsMin + freeMin + crumbsMin == windowMin;
  int get usableFreeMin => gaps.fold(0, (a, g) => a + g.usableMinutes);
}

/// [marginMinOf] returns the per-routine margin (`routine.margin_min`) for a block, or null to use [tripMarginMin].
/// Blocks always win over margins; the earliest start wins between blocks; everything is clipped to the window.
LedgerResult computeLedger(
  List<ResolvedBlock> blocks,
  DateTime windowStart,
  DateTime windowEnd, {
  required int tripMarginMin,
  required int safetyMarginPct,
  int? Function(ResolvedBlock block)? marginMinOf,
  int minGapMin = kLedgerMinGapMin,
}) {
  final total = windowEnd.difference(windowStart).inMinutes;
  if (total <= 0) return const LedgerResult(accounts: {}, freeMin: 0, crumbsMin: 0, windowMin: 0, gaps: []);

  int off(DateTime t) => t.difference(windowStart).inMinutes;
  final owner = List<String?>.filled(total, null);

  // 1) blocks: earliest start wins (stable for equal starts)
  final indexed = [for (var i = 0; i < blocks.length; i++) (i, blocks[i])]
    ..sort((a, b) {
      final c = a.$2.start.compareTo(b.$2.start);
      return c != 0 ? c : a.$1.compareTo(b.$1);
    });
  for (final it in indexed) {
    final b = it.$2;
    final lo = off(b.start) < 0 ? 0 : off(b.start);
    final hi = off(b.end) > total ? total : off(b.end);
    for (var m = lo; m < hi; m++) {
      owner[m] ??= b.kind.wire;
    }
  }

  // 2) margins around commute blocks yield to every block and to the window edges
  for (final b in blocks) {
    if (b.kind != BlockKind.commute) continue;
    final mg = marginMinOf?.call(b) ?? tripMarginMin;
    if (mg <= 0) continue;
    for (final span in [(off(b.start) - mg, off(b.start)), (off(b.end), off(b.end) + mg)]) {
      final lo = span.$1 < 0 ? 0 : span.$1;
      final hi = span.$2 > total ? total : span.$2;
      for (var m = lo; m < hi; m++) {
        owner[m] ??= kMarginAccount;
      }
    }
  }

  // 3) tally accounts and split the remaining runs into free gaps / crumbs
  final accounts = <String, int>{};
  final gaps = <Gap>[];
  var crumbs = 0;
  var free = 0;
  final pct = safetyMarginPct.clamp(0, 100);
  var i = 0;
  while (i < total) {
    final o = owner[i];
    if (o != null) {
      accounts[o] = (accounts[o] ?? 0) + 1;
      i++;
      continue;
    }
    var j = i;
    while (j < total && owner[j] == null) {
      j++;
    }
    final n = j - i;
    if (n >= minGapMin) {
      gaps.add(Gap(
        start: windowStart.add(Duration(minutes: i)),
        end: windowStart.add(Duration(minutes: j)),
        minutes: n,
        usableMinutes: (n * (100 - pct)) ~/ 100,
      ));
      free += n;
    } else {
      crumbs += n;
    }
    i = j;
  }
  final sorted = {for (final k in (accounts.keys.toList()..sort())) k: accounts[k]!};
  return LedgerResult(accounts: sorted, freeMin: free, crumbsMin: crumbs, windowMin: total, gaps: gaps);
}
