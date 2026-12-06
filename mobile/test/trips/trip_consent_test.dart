// OWNER: Member 5. First-open consent for trip tracking.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/trips/trip_consent.dart';

void main() {
  test('أول فتح والتتبّع مغلق ولم يُسأل → يُسأل', () {
    expect(shouldPromptTracking(enabled: false, prompted: false), isTrue);
  });
  test('سبق السؤال → لا يتكرر (مهما كان الجواب)', () {
    expect(shouldPromptTracking(enabled: false, prompted: true), isFalse);
  });
  test('مفعّل أصلاً (من الإعدادات) → لا حاجة للسؤال', () {
    expect(shouldPromptTracking(enabled: true, prompted: false), isFalse);
    expect(shouldPromptTracking(enabled: true, prompted: true), isFalse);
  });
}
