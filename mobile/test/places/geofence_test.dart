// OWNER: Member 5
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/places/geofence_logic.dart';
import 'package:yawmi/shared/models/models.dart';

Place place(String id, double lat, double lon, {int r = 150}) => Place(
    id: id, userId: '', createdAt: DateTime.utc(2026), updatedAt: DateTime.utc(2026),
    name: id, latitude: lat, longitude: lon, radiusM: r);

final t0 = DateTime(2026, 11, 14, 8);
// ~111 m per 0.001° latitude
const homeLat = 24.0, homeLon = 46.0;

void main() {
  test('المسافة: ~111 م لكل 0.001 درجة عرض', () {
    final d = distanceMeters(24.0, 46.0, 24.001, 46.0);
    expect(d > 105 && d < 117, isTrue);
    expect(distanceMeters(24, 46, 24, 46), 0.0);
  });

  test('الدخول يُطلق مرة واحدة فقط', () {
    final t = GeofenceTracker();
    final home = place('home', homeLat, homeLon);
    final r1 = t.update(lat: homeLat, lon: homeLon, places: [home], now: t0);
    expect(r1.events.length, 1);
    expect(r1.events.first.entered, isTrue);
    final r2 = t.update(lat: homeLat, lon: homeLon, places: [home], now: t0.add(const Duration(minutes: 5)));
    expect(r2.events.length, 0);
  });

  test('الخروج بعد تجاوز نصف القطر + الهامش فقط (لا تذبذب)', () {
    final t = GeofenceTracker();
    final home = place('home', homeLat, homeLon, r: 100);
    t.update(lat: homeLat, lon: homeLon, places: [home], now: t0);
    // 0.0011° ≈ 122 m: outside radius (100) but inside radius+margin (130) → still inside
    final r1 = t.update(lat: homeLat + 0.0011, lon: homeLon, places: [home], now: t0.add(const Duration(minutes: 1)));
    expect(r1.events.length, 0);
    // 0.002° ≈ 222 m → left
    final r2 = t.update(lat: homeLat + 0.002, lon: homeLon, places: [home], now: t0.add(const Duration(minutes: 2)));
    expect(r2.events.single.left, isTrue);
    expect(r2.events.single.placeId, 'home');
  });

  test('الانتقال بين مكانين: خروج ثم دخول بترتيب صحيح', () {
    final t = GeofenceTracker();
    final home = place('home', homeLat, homeLon);
    final uni = place('uni', homeLat + 0.05, homeLon);
    t.update(lat: homeLat, lon: homeLon, places: [home, uni], now: t0);
    final r = t.update(lat: homeLat + 0.05, lon: homeLon, places: [home, uni], now: t0.add(const Duration(minutes: 30)));
    expect(r.events.map((e) => '${e.placeId}:${e.kind.name}').toList(), ['home:left', 'uni:entered']);
  });

  test('مكان محذوف لا يطلق حدثاً', () {
    final t = GeofenceTracker();
    final home = place('home', homeLat, homeLon);
    t.update(lat: homeLat, lon: homeLon, places: [home], now: t0);
    final r = t.update(lat: homeLat, lon: homeLon, places: [], now: t0.add(const Duration(minutes: 1)));
    expect(r.events.length, 0);
    expect(t.inside.isEmpty, isTrue);
  });

  test('التواجد > 20 دقيقة في مكان غير معرّف يطلب التسمية مرة واحدة', () {
    final t = GeofenceTracker();
    final home = place('home', homeLat, homeLon);
    const lat = 25.0, lon = 47.0;
    expect(t.update(lat: lat, lon: lon, places: [home], now: t0).unknownPlaceAt, isNull);
    expect(t.update(lat: lat, lon: lon, places: [home], now: t0.add(const Duration(minutes: 19))).unknownPlaceAt, isNull);
    final r = t.update(lat: lat, lon: lon, places: [home], now: t0.add(const Duration(minutes: 21)));
    expect(r.unknownPlaceAt, isNotNull);
    expect(r.unknownPlaceAt!.lat, lat);
    final again = t.update(lat: lat, lon: lon, places: [home], now: t0.add(const Duration(minutes: 40)));
    expect(again.unknownPlaceAt, isNull);
  });

  test('التحرك يعيد عدّاد المكان المجهول', () {
    final t = GeofenceTracker();
    t.update(lat: 25.0, lon: 47.0, places: [], now: t0);
    t.update(lat: 25.1, lon: 47.0, places: [], now: t0.add(const Duration(minutes: 15)));
    final r = t.update(lat: 25.1, lon: 47.0, places: [], now: t0.add(const Duration(minutes: 30)));
    expect(r.unknownPlaceAt, isNull); // only 15 min at the new spot
  });

  test('استعادة الحالة المحفوظة تمنع دخولاً مكرراً', () {
    final t = GeofenceTracker(initialInside: {'home'});
    final home = place('home', homeLat, homeLon);
    expect(t.update(lat: homeLat, lon: homeLon, places: [home], now: t0).events.length, 0);
  });
}
