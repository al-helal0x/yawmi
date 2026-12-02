// OWNER: Member 5
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../../shared/time_utils.dart';

final journalProvider = StreamProvider<List<JournalEntry>>((ref) => repoOf<JournalEntry>().watch());

/// Newest day first.
List<JournalEntry> sortedEntries(List<JournalEntry> all) {
  final l = all.where((e) => e.deletedAt == null).toList()
    ..sort((a, b) {
      final c = b.entryDate.compareTo(a.entryDate);
      return c != 0 ? c : b.updatedAt.compareTo(a.updatedAt);
    });
  return l;
}

JournalEntry? entryForDate(List<JournalEntry> all, String isoDate) {
  for (final e in sortedEntries(all)) {
    if (e.entryDate == isoDate) return e;
  }
  return null;
}

String todayIso() => toIsoDate(DateTime.now());
