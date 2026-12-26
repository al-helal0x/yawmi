// OWNER: Member 4. Task reminders follow what a pull brings (contracts/today_v2.md §4). Pure Dart.

/// Runs [reschedule] when a pull changed `ideas`. Never throws: a reminder problem must not fail a sync.
class AfterIdeasPull {
  AfterIdeasPull(this.reschedule);

  final Future<void> Function() reschedule;
  bool _running = false;
  bool _again = false;

  /// [pulledTables] is `SyncCore.pulledTables`; the `ideas` mark is taken out of it. One run at a time: a change that
  /// arrives during a run makes it go once more.
  Future<void> run(Set<String> pulledTables) async {
    if (!pulledTables.remove('ideas')) return;
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    do {
      _again = false;
      try {
        await reschedule();
      } catch (_) {}
    } while (_again);
    _running = false;
  }
}
