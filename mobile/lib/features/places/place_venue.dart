// OWNER: Member 5. Pure logic for the mosque mark on a place (`places.prayer_venue`, contracts/phase4_prayer.md section 1).
// "venue" (prayer) is a different concept from `PlaceKind`; this file never touches `kind`.
import '../../shared/models/models.dart';

/// Allowed stored values; the first entry (null) means "no mark".
const List<String?> kPlaceVenueChoices = [null, 'mosque_home', 'mosque_campus', 'mosque_travel'];

/// Null or any value outside the contract becomes null (no mark).
String? normalizePrayerVenue(String? v) {
  if (v == 'mosque_home' || v == 'mosque_campus' || v == 'mosque_travel') return v;
  return null;
}

/// The mark currently stored on a place (null = none).
String? venueOfPlace(Place p) => normalizePrayerVenue(p.prayerVenue);

/// Copy of [p] with the mark set; null writes null. Only `prayer_venue` changes (kind and the rest stay).
Place placeWithVenue(Place p, String? venue) => p.copyWithJson({'prayer_venue': normalizePrayerVenue(venue)});
