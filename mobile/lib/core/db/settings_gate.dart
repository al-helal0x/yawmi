// OWNER: Member 4. Synchronous view of "is onboarding complete?" for the (synchronous) router redirect.
import 'dart:async';

import '../../shared/models/models.dart';
import '../../shared/repo.dart';

/// `authRedirect` must answer synchronously, but settings live in an async repo. The gate keeps the latest
/// answer in memory; it is initialised in `bootstrapRepos()` and kept fresh by watching the repo.
class SettingsGate {
  SettingsGate._();

  static bool _complete = false;
  static bool _loaded = false;
  static StreamSubscription<List<UserSettings>>? _sub;

  /// True once a non-deleted `user_settings` row with a location exists.
  static bool get onboardingComplete => _complete;

  /// False until the first read finished.
  static bool get loaded => _loaded;

  static bool isComplete(Iterable<UserSettings> rows) => rows.any((s) => s.deletedAt == null && s.latitude != null && s.longitude != null);

  static Future<void> init() async {
    await _sub?.cancel();
    final repo = repoOf<UserSettings>();
    _complete = isComplete(await repo.list());
    _loaded = true;
    _sub = repo.watch().listen((rows) => _complete = isComplete(rows));
  }

  /// Re-read now (e.g. right after a pull on login).
  static Future<void> refresh() async {
    _complete = isComplete(await repoOf<UserSettings>().list());
    _loaded = true;
  }
}
