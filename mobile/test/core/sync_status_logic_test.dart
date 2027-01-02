// OWNER: Member 4. The words of the "حالة المزامنة" screen: neutral, never blaming.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/core/sync/sync_core.dart' show SyncStatus;
import 'package:yawmi/core/sync/sync_reliability.dart';
import 'package:yawmi/core/sync/sync_v2.dart';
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

  test('with a conflict the indicator never says synced', () {
    expect(syncStatusWord(SyncStatus.idle, needsSignIn: false, conflicts: 1), SyncStatusStrings.conflictWaiting);
    expect(syncStatusWord(SyncStatus.offline, needsSignIn: false, conflicts: 1), SyncStatusStrings.offline);
  });

  test('a conflict shows only the fields that differ, with both values', () {
    final d = differences(
      {'id': 'g1', 'title': 'phone', 'active': true, 'deleted_at': null, 'updated_at': 'a'},
      {'id': 'g1', 'title': 'web', 'active': true, 'deleted_at': '2026-12-27T10:00:00.000Z', 'updated_at': 'b', 'rev': 2, 'write_id': 'w'},
    );
    expect([for (final x in d) '${x.label}|${x.mine}|${x.theirs}'], ['العنوان|phone|web', 'محذوف|لا|نعم']);
    expect(recordTitle('goals', {'title': 'phone'}), 'phone');
    expect(recordTitle('quran_segments', {'surah': 2, 'ayah_from': 1, 'ayah_to': 5}), '2: 1–5');
  });

  test('a choice applies only to the versions that were shown', () {
    const state = SyncRowState(data: {'id': 'g1', 'title': 'phone'}, dirty: true, baseRev: 1, writeId: 'a1', conflict: {'id': 'g1', 'title': 'web', 'rev': 2});
    const shown = SyncConflict(table: 'goals', id: 'g1', mine: {'id': 'g1', 'title': 'phone'}, theirs: {'id': 'g1', 'title': 'web', 'rev': 2});
    expect(resolveShown(state, shown, kKeepMine, 'a2')!.baseRev, 2);
    expect(resolveShown(state, shown, kKeepTheirs, 'a2')!.data['title'], 'web');
    const edited = SyncConflict(table: 'goals', id: 'g1', mine: {'id': 'g1', 'title': 'older'}, theirs: {'id': 'g1', 'title': 'web', 'rev': 2});
    expect(resolveShown(state, edited, kKeepTheirs, 'a2'), null);
    const newer = SyncConflict(table: 'goals', id: 'g1', mine: {'id': 'g1', 'title': 'phone'}, theirs: {'id': 'g1', 'title': 'web 0', 'rev': 1});
    expect(resolveShown(state, newer, kKeepMine, 'a2'), null);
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
