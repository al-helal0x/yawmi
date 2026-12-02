// OWNER: Member 5
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import 'idea_text.dart';

final ideasProvider = StreamProvider<List<Idea>>((ref) => repoOf<Idea>().watch());

/// null = "الكل" (everything except archived).
final ideaStatusFilterProvider = StateProvider<IdeaStatus?>((ref) => null);
final ideaQueryProvider = StateProvider<String>((ref) => '');

final visibleIdeasProvider = Provider<AsyncValue<List<Idea>>>((ref) {
  final status = ref.watch(ideaStatusFilterProvider);
  final query = ref.watch(ideaQueryProvider);
  return ref.watch(ideasProvider).whenData((all) => filterIdeas(all, status: status, query: query));
});

/// Saves a new inbox idea. Purely local (works offline): the repo marks it dirty for sync.
/// Returns null when [text] is blank.
Future<Idea?> captureIdea({
  required String text,
  IdeaKind kind = IdeaKind.other,
  IdeaSource source = IdeaSource.typed,
  String? linkUrl,
  bool fromShare = false,
}) async {
  final d = fromShare ? draftFromShared(text) : draftFromText(text);
  if (d == null) return null;
  final idea = Idea.create(
    title: d.title,
    body: d.body,
    kind: kind,
    source: source,
    linkUrl: linkUrl ?? d.linkUrl,
  );
  return repoOf<Idea>().upsert(idea);
}
