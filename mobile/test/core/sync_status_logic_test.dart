// OWNER: Member 4. The words of the "حالة المزامنة" screen: neutral, never blaming.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/core/sync/sync_core.dart' show SyncStatus;
import 'package:yawmi/core/sync/sync_reliability.dart';
import 'package:yawmi/features/settings/sync_status_logic.dart';
import 'package:yawmi/features/settings/sync_status_strings.dart';

void main() {
  test('every status has its own neutral words; an invalid refresh token asks to sign in again', () {
    final words = {for (final s in SyncStatus.values) s: syncStatusWord(s, needsSignIn: false)};
    expect(words.values.toSet().length, SyncStatus.values.length);
    for (final s in SyncStatus.values) {
      expect(syncStatusWord(s, needsSignIn: true), 'سجّل الدخول من جديد');
    }
  });

  test('every event kind of the log has a label', () {
    for (final k in [kEvOk, kEvOffline, kEvAuth, kEvSignInAgain, kEvWatchdog, kEvRemoteError, kEvError, kEvRealtimeDown, kEvRealtimeUp]) {
      expect(SyncStatusStrings.kinds[k], isNotNull, reason: k);
    }
  });

  test('an event line: time, words, table, code, repeat count', () {
    final e = SyncEvent(at: DateTime(2026, 12, 20, 9, 5), kind: kEvRemoteError, table: 'goals', code: '23505', count: 3);
    expect(eventLine(e), '09:05 · ردّ غير متوقع من الخادم · goals · 23505 · ×3');
    expect(eventLine(SyncEvent(at: DateTime(2026, 12, 20, 9, 5), kind: kEvOk)), '09:05 · تمت المزامنة');
  });

  test('unsent changes: only the tables with something', () {
    expect(unsentLines({'goals': 2, 'ideas': 0, 'places': 1}), ['goals: 2', 'places: 1']);
    expect(unsentLines(const {}), isEmpty);
  });

  test('the newest event comes first', () {
    final a = SyncEvent(at: DateTime(2026, 12, 20, 9), kind: kEvOk);
    final b = SyncEvent(at: DateTime(2026, 12, 20, 10), kind: kEvOffline);
    expect(eventsNewestFirst([a, b]).first, b);
  });
}
