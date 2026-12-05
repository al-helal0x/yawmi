// OWNER: Member 5. Rule P: prefilled duration when adding a trip A -> B (contracts/phase3_routines.md §3).
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/places/geofence_logic.dart';
import 'package:yawmi/features/trips/trip_logic.dart';
import 'package:yawmi/features/trips/trip_prefill.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

final t0 = DateTime.utc(2026);

Routine routine({String id = 'r', String? from = 'home', String? to = 'uni', int? dur = 30, bool active = true, BlockKind kind = BlockKind.commute, EndMode end = EndMode.duration, StartMode start = StartMode.fixed, String? st, String? en, int order = 0}) =>
    Routine(id: id, userId: '', createdAt: t0, updatedAt: t0, title: 'r', kind: kind, dayOfWeek: 1, sortOrder: order,
        startMode: start, startTime: st, endMode: end, endTime: en, durationMin: dur, active: active, fromPlaceId: from, toPlaceId: to);

int _n = 0;
Trip trip(int min, {String from = 'home', String to = 'uni', int day = 1, bool deleted = false}) => Trip(
    id: 't${_n++}', userId: '', createdAt: t0, updatedAt: t0, fromPlaceId: from, toPlaceId: to,
    startedAt: DateTime.utc(2026, 11, day, 8), durationMin: min, deletedAt: deleted ? t0 : null);

TripPrefill? prefill(List<Routine> r, List<Trip> t, {String? from = 'home', String? to = 'uni'}) =>
    tripPrefill(fromId: from, toId: to, routines: r, trips: t);

void main() {
  group('roundHalfUpMean', () {
    test('نصف يُقرَّب للأعلى (وليس لأقرب زوجي)', () {
      expect(roundHalfUpMean(65, 2), 33); // 32.5 -> 33
      expect(roundHalfUpMean(75, 2), 38); // 37.5 -> 38 (banker's would give 38 too)
      expect(roundHalfUpMean(85, 2), 43); // 42.5 -> 43 (banker's would give 42)
      expect(roundHalfUpMean(10, 3), 3); // 3.33 -> 3
      expect(roundHalfUpMean(11, 3), 4); // 3.67 -> 4
    });
  });

  group('tripPrefill', () {
    test('لا روتين ولا رحلات → لا تعبئة', () => expect(prefill([], []), isNull));

    test('روتين معروف فقط → مدته', () {
      final p = prefill([routine(dur: 30)], [])!;
      expect(p.minutes, 30);
      expect(p.fromRoutine, isTrue);
      expect(p.tripCount, 0);
    });

    test('رحلات فقط → متوسطها', () {
      final p = prefill([], [trip(40), trip(50)])!;
      expect(p.minutes, 45);
      expect(p.fromRoutine, isFalse);
      expect(p.tripCount, 2);
    });

    test('الروتين + رحلة: يُحسب الروتين ملاحظةً أولى (30 و35 → 32.5 → 33)', () {
      final p = prefill([routine(dur: 30)], [trip(35)])!;
      expect(p.minutes, 33);
      expect(p.fromRoutine, isTrue);
    });

    test('7 رحلات + الروتين = نافذة 8 كاملة', () {
      final p = prefill([routine(dur: 100)], [for (var i = 0; i < 7; i++) trip(10, day: i + 1)])!;
      expect(p.fromRoutine, isTrue);
      expect(p.minutes, 21); // (100 + 7*10) / 8 = 21.25 -> floor((2*170+8)/16) = 21
    });

    test('8 رحلات فأكثر: لا يدخل الروتين ولا الأقدم من آخر 8', () {
      // 9 trips: the oldest (day 1) is 1000 and must be dropped; the other 8 are 10 each
      final trips = [trip(1000, day: 1), for (var i = 2; i <= 9; i++) trip(10, day: i)];
      final p = prefill([routine(dur: 500)], trips)!;
      expect(p.minutes, 10);
      expect(p.fromRoutine, isFalse);
      expect(p.tripCount, 8);
    });

    test('الأقدم أولاً بغض النظر عن ترتيب القائمة', () {
      final shuffled = [for (var i = 9; i >= 2; i--) trip(10, day: i), trip(1000, day: 1)];
      expect(prefill([], shuffled)!.minutes, 10);
    });

    test('أزواج أخرى والمحذوفة وغير النشطة وغير commute وA==B تُتجاهل', () {
      final p = prefill(
        [routine(dur: 999, active: false), routine(dur: 999, kind: BlockKind.course), routine(dur: 999, from: 'uni', to: 'home')],
        [trip(999, from: 'uni', to: 'home'), trip(999, deleted: true), trip(20)],
      )!;
      expect(p.minutes, 20);
      expect(p.fromRoutine, isFalse);
      expect(prefill([routine()], [trip(10)], from: 'home', to: 'home'), isNull);
      expect(prefill([routine()], [], from: null, to: 'uni'), isNull);
    });

    test('مدة الروتين من وقتي بداية/نهاية ثابتين، وغير القابل للحساب يُتجاهل', () {
      expect(routineDurationMin(routine(end: EndMode.fixed, st: '07:00', en: '08:30', dur: null)), 90);
      expect(routineDurationMin(routine(end: EndMode.fixed, st: '08:30', en: '07:00', dur: null)), isNull);
      expect(routineDurationMin(routine(end: EndMode.prayerRelative, dur: null)), isNull);
      expect(routineDurationMin(routine(start: StartMode.prayerRelative, end: EndMode.fixed, en: '09:00', dur: null)), isNull);
      // not computable -> only the trips are used
      final p = prefill([routine(end: EndMode.prayerRelative, dur: null)], [trip(25)])!;
      expect(p.minutes, 25);
      expect(p.fromRoutine, isFalse);
    });

    test('أول روتين مطابق (حسب sort_order) صالح للحساب هو المعتمد', () {
      final p = prefill([routine(id: 'b', dur: 60, order: 2), routine(id: 'a', dur: 20, order: 1)], [])!;
      expect(p.minutes, 20);
    });
  });

  group('الرحلات التلقائية تغذّي القاعدة P (سلسلة كاملة)', () {
    final home = DateTime(2026, 11, 14, 8, 0);
    PlaceEvent left(String id, DateTime at) => PlaceEvent(placeId: id, kind: PlaceEventKind.left, at: at);
    PlaceEvent entered(String id, DateTime at) => PlaceEvent(placeId: id, kind: PlaceEventKind.entered, at: at);

    test('خروج من البيت ودخول الجامعة ← Trip تلقائي ← يدخل متوسط الاقتراح التالي', () {
      final b = TripBuilder();
      b.onEvent(left('home', home));
      final auto = b.onEvent(entered('uni', home.add(const Duration(minutes: 50))))!;
      // the recorded trip carries everything rule P needs
      expect(auto.fromPlaceId, 'home');
      expect(auto.toPlaceId, 'uni');
      expect(auto.durationMin, 50);
      expect(auto.source, TripSource.auto);
      expect(auto.deletedAt, isNull);
      // routine says 60, the recorded trip says 50 -> (60+50)/2 = 55
      final p = prefill([routine(dur: 60)], [auto])!;
      expect(p.minutes, 55);
      expect(p.tripCount, 1);
    });

    test('الرحلة اليدوية والتلقائية سواء في التعبئة', () {
      final auto = Trip.create(fromPlaceId: 'home', toPlaceId: 'uni', startedAt: home.toUtc(), durationMin: 40, source: TripSource.auto);
      final manual = Trip.create(fromPlaceId: 'home', toPlaceId: 'uni', startedAt: home.add(const Duration(days: 1)).toUtc(), durationMin: 50, source: TripSource.manual);
      expect(prefill([], [auto, manual])!.minutes, 45);
    });
  });
}
