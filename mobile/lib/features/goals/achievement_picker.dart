// OWNER: Member 5. «ما أنجزته» (/goals?new=1): the existing activity log of a goal. With several active goals the
// goal is chosen first; with none, the existing goal form opens.
import 'package:flutter/material.dart';
import '../../shared/models/models.dart';
import 'activity_log_sheet.dart';
import 'goal_form.dart';
import 'goals_strings.dart';

Future<void> showAchievementForm(BuildContext context, List<Goal> goals) async {
  final active = [for (final g in goals) if (g.deletedAt == null && g.active) g];
  if (active.isEmpty) return showGoalForm(context);
  if (active.length == 1) return showActivityLogSheet(context, active.single);
  final goal = await showModalBottomSheet<Goal>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (c) => ListView(shrinkWrap: true, children: [
      ListTile(title: Text(GoalsStrings.achievementTitle, style: Theme.of(c).textTheme.titleMedium)),
      for (final g in active) ListTile(title: Text(g.title), onTap: () => Navigator.pop(c, g)),
    ]),
  );
  if (goal != null && context.mounted) await showActivityLogSheet(context, goal);
}
