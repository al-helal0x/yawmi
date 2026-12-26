// OWNER: Member 5. Live rows of "محفوظي" (local first: works offline).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/models/models.dart';
import '../../../shared/repo.dart';

/// The user's live (non-deleted) memorized segments.
final quranSegmentsProvider = StreamProvider<List<QuranSegmentRow>>((ref) => repoOf<QuranSegmentRow>().watch());

/// The live test log, read to compute today's strength.
final quranLibraryTestsProvider = StreamProvider<List<QuranTestRow>>((ref) => repoOf<QuranTestRow>().watch());
