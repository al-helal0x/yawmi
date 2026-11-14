// OWNER: Member 4. Router redirect decision + settings input parsing.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/auth/redirect_logic.dart';
import 'package:yawmi/features/settings/settings_logic.dart';

void main() {
  group('decideRedirect', () {
    String? d(bool signedIn, bool done, String path) => decideRedirect(signedIn: signedIn, onboardingComplete: done, path: path);
    test('signed out -> /login (and stays there)', () {
      expect(d(false, false, '/today'), '/login');
      expect(d(false, true, '/settings'), '/login');
      expect(d(false, false, '/login'), isNull);
    });
    test('signed in without onboarding -> /onboarding', () {
      expect(d(true, false, '/today'), '/onboarding');
      expect(d(true, false, '/onboarding'), isNull);
      expect(d(true, false, '/login'), '/onboarding');
    });
    test('signed in and complete', () {
      expect(d(true, true, '/today'), isNull);
      expect(d(true, true, '/login'), '/today');
      expect(d(true, true, '/onboarding'), isNull);
    });
  });

  group('settings parsing', () {
    test('Arabic-Indic digits and separators', () {
      expect(normalizeDigits('٢١٫٤٢'), '21.42');
      expect(normalizeDigits('۴۸٫۵'), '48.5');
      expect(normalizeDigits('48,58'), '48.58');
    });
    test('bounded numbers', () {
      expect(parseBounded('٤٨٫٥٨', min: -90, max: 90), 48.58);
      expect(parseBounded('91', min: -90, max: 90), isNull);
      expect(parseBounded('abc', min: -90, max: 90), isNull);
      expect(parseBounded('', min: -90, max: 90), isNull);
      expect(parseBounded(null, min: -90, max: 90), isNull);
      expect(parseIntBounded('٩٠', min: 0, max: 600), 90);
      expect(parseIntBounded('-1', min: 0, max: 600), isNull);
      expect(parseIntBounded('1.5', min: 0, max: 600), isNull);
    });
  });
}
