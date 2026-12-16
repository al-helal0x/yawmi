// OWNER: Member 5. Ideas inbox: status filter, local search, pinning.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import 'idea_reminders.dart' show prayerReminderLabel;
import 'ideas_providers.dart';
import 'ideas_strings.dart';
import 'quick_capture_sheet.dart';

class IdeasPage extends ConsumerWidget {
  const IdeasPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ideas = ref.watch(visibleIdeasProvider);
    final status = ref.watch(ideaStatusFilterProvider);
    final query = ref.watch(ideaQueryProvider);
    final showTasks = ref.watch(ideaShowTasksProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text(IdeasStrings.title),
        actions: [
          IconButton(tooltip: IdeasStrings.openTasksScreen, icon: const Icon(Icons.task_alt), onPressed: () => context.push('/tasks')),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: TextField(
              decoration: const InputDecoration(
                hintText: IdeasStrings.searchHint,
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
                isDense: true,
              ),
              onChanged: (v) => ref.read(ideaQueryProvider.notifier).state = v,
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(
                    label: const Text(IdeasStrings.filterAll),
                    selected: status == null,
                    onSelected: (_) => ref.read(ideaStatusFilterProvider.notifier).state = null,
                  ),
                ),
                for (final s in IdeaStatus.values)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: ChoiceChip(
                      label: Text(s.labelAr),
                      selected: status == s,
                      onSelected: (_) => ref.read(ideaStatusFilterProvider.notifier).state = s,
                    ),
                  ),
                // tasks live on /tasks; this chip lets them show in the list too
                FilterChip(
                  label: const Text(IdeasStrings.showTasks),
                  selected: showTasks,
                  onSelected: (v) => ref.read(ideaShowTasksProvider.notifier).state = v,
                ),
              ],
            ),
          ),
          Expanded(
            child: ideas.when(
              skipLoadingOnReload: true,
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('$e')),
              data: (list) => list.isEmpty
                  ? _Empty(filtered: query.isNotEmpty || status != null)
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
                      itemCount: list.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) => _IdeaTile(idea: list[i]),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.filtered});
  final bool filtered;
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.lightbulb_outline, size: 56, color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 12),
          Text(filtered ? IdeasStrings.emptyFiltered : IdeasStrings.emptyTitle,
              style: Theme.of(context).textTheme.titleMedium),
          if (!filtered) ...[
            const SizedBox(height: 4),
            const Text(IdeasStrings.emptyHint, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => showQuickCaptureSheet(context),
              icon: const Icon(Icons.add),
              label: const Text(IdeasStrings.emptyAction),
            ),
          ],
        ]),
      ),
    );
  }
}

class _IdeaTile extends StatelessWidget {
  const _IdeaTile({required this.idea});
  final Idea idea;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        onTap: () => context.push('/ideas/${idea.id}'),
        leading: idea.kind == IdeaKind.task ? Icon(Icons.task_alt, color: cs.primary) : null,
        title: Text(idea.title, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(spacing: 6, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(idea.kind.labelAr, style: TextStyle(color: cs.primary, fontSize: 12)),
            Text('· ${idea.status.labelAr}', style: const TextStyle(fontSize: 12)),
            if (idea.source == IdeaSource.voice) const Icon(Icons.mic, size: 14),
            if (idea.source == IdeaSource.share) const Icon(Icons.share, size: 14),
            if (idea.remindAt != null) const Icon(Icons.alarm, size: 14),
            if (idea.remindPrayer != null)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.mosque_outlined, size: 14, color: cs.primary),
                const SizedBox(width: 2),
                Text(prayerReminderLabel(idea.remindPrayer!, idea.remindOffsetMin), style: TextStyle(fontSize: 12, color: cs.primary)),
              ]),
            for (final t in idea.tags.take(3)) Text('#$t', style: const TextStyle(fontSize: 12)),
          ]),
        ),
        trailing: IconButton(
          tooltip: idea.pinned ? IdeasStrings.unpin : IdeasStrings.pin,
          icon: Icon(idea.pinned ? Icons.push_pin : Icons.push_pin_outlined),
          onPressed: () => repoOf<Idea>().upsert(idea.copyWithJson({'pinned': !idea.pinned})),
        ),
      ),
    );
  }
}
