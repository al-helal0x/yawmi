// OWNER: Member 5
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/places/geofence_logic.dart';
import 'package:yawmi/features/trips/trip_logic.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

final t0 = DateTime(2026, 11, 14, 7, 30);
PlaceEvent left(String id, DateTime at) => PlaceEvent(placeId: id, kind: PlaceEventKind.left, at: at);
PlaceEvent entered(String id, DateTime at) => PlaceEvent(placeId: id, kind: PlaceEventKind.entered, at: at);
Trip trip(String? f, String? t, int? m) => Trip(
    id: '$f$t$m${DateTime.now().microsecondsSinceEpoch}', userId: '', createdAt: DateTime.utc(2026), updatedAt: DateTime.utc(2026),
    fromPlaceId: f, toPlaceId: t, startedAt: DateTime.utc(2026, 11, 14), durationMin: m);

void main() {
  group('TripBuilder', () {
    test('خروج ثم دخول مكان آخر = رحلة تلقائية', () {
      final b = TripBuilder();
      expect(b.onEvent(left('home', t0)), isNull);
      final t = b.onEvent(entered('uni', t0.add(const Duration(minutes: 42))))!;
      expect(t.fromPlaceId, 'home');
      expect(t.toPlaceId, 'uni');
      expect(t.durationMin, 42);
      expect(t.source, TripSource.auto);
      expect(t.startedAt, t0.toUtc());
    });

    test('العودة لنفس المكان ليست رحلة', () {
      final b = TripBuilder();
      b.onEvent(left('home', t0));
      expect(b.onEvent(entered('home', t0.add(const Duration(minutes: 10)))), isNull);
      expect(b.pending, isNull);
    });

    test('دخول بلا خروج سابق لا يصنع رحلة', () {
      expect(TripBuilder().onEvent(entered('uni', t0)), isNull);
    });

    test('فجوة أطول من 6 ساعات تُهمل', () {
      final b = TripBuilder();
      b.onEvent(left('home', t0));
      expect(b.onEvent(entered('uni', t0.add(const Duration(hours: 7)))), isNull);
    });

    test('أقل من دقيقة تُسجَّل دقيقة واحدة', () {
      final b = TripBuilder();
      b.onEvent(left('a', t0));
      expect(b.onEvent(entered('b', t0.add(const Duration(seconds: 10))))!.durationMin, 1);
    });

    test('الحالة المعلّقة المستعادة تكمل الرحلة', () {
      final b = TripBuilder(pending: PendingLeave('home', t0));
      expect(b.onEvent(entered('work', t0.add(const Duration(minutes: 25))))!.durationMin, 25);
    });
  });

  group('routeStats', () {
    test('متوسط لكل مسار مرتبة بالأكثر تكراراً', () {
      final s = routeStats([
        trip('h', 'u', 30), trip('h', 'u', 40), trip('h', 'u', 35),
        trip('u', 'h', 50),
        trip('h', null, 20), trip(null, 'u', 20), trip('h', 'u', null),
      ]);
      expect(s.length, 2);
      expect(s.first.fromId, 'h');
      expect(s.first.count, 3);
      expect(s.first.avgMin, 35);
      expect(s.last.avgMin, 50);
    });
  });
}
