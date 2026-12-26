// OWNER: Member 4. contracts/navigation_ui.md §1: every route has its section.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/core/ui/nav_sections.dart';

void main() {
  test('every route belongs to its section', () {
    const cases = <String, AppSection>{
      '/today': AppSection.today,
      '/week': AppSection.schedule,
      '/routines': AppSection.schedule,
      '/trips': AppSection.schedule,
      '/places': AppSection.schedule,
      '/goals': AppSection.goals,
      '/quran': AppSection.goals,
      '/quran/today': AppSection.goals,
      '/sleep': AppSection.goals,
      '/stats': AppSection.goals,
      '/tasks': AppSection.notebook,
      '/ideas': AppSection.notebook,
      '/ideas/x': AppSection.notebook,
      '/journal': AppSection.notebook,
      '/today?new=1': AppSection.today,
    };
    for (final c in cases.entries) {
      expect(sectionFor(c.key), c.value, reason: c.key);
    }
  });

  test('settings, onboarding, login and unknown paths select nothing', () {
    for (final p in ['/settings', '/settings/sync-status', '/settings/account', '/onboarding', '/login', '/', '']) {
      expect(sectionFor(p), isNull, reason: p);
    }
  });

  test('matching stops at segment boundaries', () {
    expect(sectionFor('/goalsx'), isNull);
    expect(sectionFor('/todayx/today'), isNull);
    expect(tabFor('/quran/today'), '/quran');
    expect(tabFor('/ideas/x'), '/ideas');
  });

  test('tabs are in the order of the contract', () {
    expect(kSectionTabs[AppSection.schedule], ['/week', '/routines', '/trips', '/places']);
    expect(kSectionTabs[AppSection.goals], ['/goals', '/quran', '/sleep', '/stats']);
    expect(kSectionTabs[AppSection.notebook], ['/tasks', '/ideas', '/journal']);
  });
}
