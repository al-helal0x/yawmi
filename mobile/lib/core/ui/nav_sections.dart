// OWNER: Member 4. The sections of the app and their tabs (contracts/navigation_ui.md §1). Pure: no Flutter.

enum AppSection { today, schedule, goals, notebook }

/// The tab paths of every section, in the order shown. `today` has a single page and draws no tabs.
const Map<AppSection, List<String>> kSectionTabs = {
  AppSection.today: ['/today'],
  AppSection.schedule: ['/week', '/routines', '/trips', '/places'],
  AppSection.goals: ['/goals', '/quran', '/sleep', '/stats'],
  AppSection.notebook: ['/tasks', '/ideas', '/journal'],
};

/// The tab that owns [path]: the longest match on segment boundaries (`/quran/today` belongs to `/quran`,
/// `/goalsx` to nothing). Null outside the sections (settings, onboarding, login).
String? tabFor(String path) {
  final clean = path.split('?').first.split('#').first;
  String? best;
  for (final tabs in kSectionTabs.values) {
    for (final tab in tabs) {
      final matches = clean == tab || clean.startsWith('$tab/');
      if (matches && (best == null || tab.length > best.length)) best = tab;
    }
  }
  return best;
}

/// The section that holds [path], or null when no section is selected.
AppSection? sectionFor(String path) {
  final tab = tabFor(path);
  if (tab == null) return null;
  for (final e in kSectionTabs.entries) {
    if (e.value.contains(tab)) return e.key;
  }
  return null;
}
