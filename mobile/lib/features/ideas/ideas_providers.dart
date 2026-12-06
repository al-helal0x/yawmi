// OWNER: Member 5
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import 'idea_text.dart';
import 'task_logic.dart';

final ideasProvider = StreamProvider<List<Idea>>((ref) => repoOf<Idea>().watch());

/// null = "الكل" (everything except archived).
final ideaStatusFilterProvider = StateProvider<IdeaStatus?>((ref) => null);
final ideaQueryProvider = StateProvider<String>((ref) => '');

/// The Ideas list hides kind='task' by default (tasks have their own screen); this switch shows them too.
final ideaShowTasksProvider = StateProvider<bool>((ref) => false);

final visibleIdeasProvider = Provider<AsyncValue<List<Idea>>>((ref) {
  final status = ref.watch(ideaStatusFilterProvider);
  final query = ref.watch(ideaQueryProvider);
  final includeTasks = ref.watch(ideaShowTasksProvider);
  return ref.watch(ideasProvider).whenData((all) => filterIdeas(all, status: status, query: query, includeTasks: includeTasks));
});

class TaskLists {
  const TaskLists({required this.open, required this.done});
  final List<Idea> open;
  final List<Idea> done;
}

/// Open (urgent first, then due/overdue, then newest) and ticked tasks.
final tasksProvider = Provider<AsyncValue<TaskLists>>((ref) {
  return ref.watch(ideasProvider).whenData((all) => TaskLists(open: openTasks(all, todayIsoOf(DateTime.now())), done: doneTasks(all)));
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
    // a task is born open (status active); other ideas go to the inbox
    status: initialStatusFor(kind),
    source: source,
    linkUrl: linkUrl ?? d.linkUrl,
  );
  return repoOf<Idea>().upsert(idea);
}
