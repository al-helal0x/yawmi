// OWNER: Member 5. Mosque mark on a place (prayer_venue): pure logic, no widgets.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/places/place_venue.dart';
import 'package:yawmi/features/places/places_strings.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

Place place({String? venue, PlaceKind kind = PlaceKind.other}) => Place(
      id: 'p1', userId: '', createdAt: DateTime.utc(2026), updatedAt: DateTime.utc(2026),
      name: 'مكان', kind: kind, latitude: 25.0, longitude: 47.0, prayerVenue: venue);

void main() {
  test('الخيارات: بلا علامة ثم الثلاثة بالأسماء الحرفية', () {
    expect(kPlaceVenueChoices, [null, 'mosque_home', 'mosque_campus', 'mosque_travel']);
  });

  test('كل خيار له تسمية عربية مختلفة', () {
    final labels = [for (final v in kPlaceVenueChoices) PlacesStrings.venueLabel(v)];
    expect(labels.toSet().length, 4);
    expect(PlacesStrings.venueLabel(null), 'بلا علامة');
    expect(PlacesStrings.venueLabel('mosque_home'), 'مسجد الحي أو البيت');
    expect(PlacesStrings.venueLabel('mosque_campus'), 'مسجد الجامعة أو العمل');
    expect(PlacesStrings.venueLabel('mosque_travel'), 'مسجد في السفر');
  });

  test('الحفظ والقراءة: العلامة تُكتب في prayer_venue وتعود كما هي', () {
    for (final v in ['mosque_home', 'mosque_campus', 'mosque_travel']) {
      final saved = placeWithVenue(place(), v);
      expect(saved.prayerVenue, v);
      expect(saved.toJson()['prayer_venue'], v);
      expect(venueOfPlace(Place.fromJson(saved.toJson())), v);
    }
  });

  test('الرجوع إلى «بلا علامة» يكتب null', () {
    final marked = place(venue: 'mosque_campus');
    expect(venueOfPlace(marked), 'mosque_campus');
    final cleared = placeWithVenue(marked, null);
    expect(cleared.prayerVenue, isNull);
    expect(cleared.toJson().containsKey('prayer_venue'), isTrue);
    expect(cleared.toJson()['prayer_venue'], isNull);
    expect(venueOfPlace(Place.fromJson(cleared.toJson())), isNull);
  });

  test('قيمة غريبة تُعامل كأنها بلا علامة', () {
    expect(normalizePrayerVenue('home'), isNull);
    expect(normalizePrayerVenue(''), isNull);
    expect(placeWithVenue(place(), 'x').prayerVenue, isNull);
  });

  test('«المسجد» مفهوم مستقل: kind وباقي الحقول لا تتغير', () {
    final before = place(kind: PlaceKind.home);
    final after = placeWithVenue(before, 'mosque_home');
    expect(after.kind, PlaceKind.home);
    expect(after.name, before.name);
    expect(after.latitude, before.latitude);
    expect(after.longitude, before.longitude);
    expect(after.radiusM, before.radiusM);
    expect(after.id, before.id);
  });

  test('Place.create يحفظ العلامة ويقبل غيابها', () {
    expect(Place.create(name: 'a', latitude: 1, longitude: 2).prayerVenue, isNull);
    expect(Place.create(name: 'a', latitude: 1, longitude: 2, prayerVenue: 'mosque_travel').prayerVenue, 'mosque_travel');
  });
}
