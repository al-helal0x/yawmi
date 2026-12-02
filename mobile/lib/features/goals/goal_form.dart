// OWNER: Member 5. Create/edit a goal in a bottom sheet.
import 'package:flutter/material.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import 'goals_strings.dart';

Future<void> showGoalForm(BuildContext context, {Goal? goal}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _GoalForm(goal: goal),
  );
}

class _GoalForm extends StatefulWidget {
  const _GoalForm({this.goal});
  final Goal? goal;
  @override
  State<_GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends State<_GoalForm> {
  late final TextEditingController _title = TextEditingController(text: widget.goal?.title ?? '');
  late final TextEditingController _target =
      TextEditingController(text: '${widget.goal?.weeklyTargetMin ?? 60}');
  late GoalDomain _domain = widget.goal?.domain ?? GoalDomain.other;
  late bool _active = widget.goal?.active ?? true;
  String? _titleErr;
  String? _targetErr;

  @override
  void dispose() {
    _title.dispose();
    _target.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    final target = int.tryParse(_target.text.trim());
    setState(() {
      _titleErr = title.isEmpty ? GoalsStrings.titleRequired : null;
      _targetErr = (target == null || target < 0) ? GoalsStrings.targetInvalid : null;
    });
    if (_titleErr != null || _targetErr != null) return;
    final g = widget.goal;
    if (g == null) {
      await repoOf<Goal>().upsert(Goal.create(title: title, domain: _domain, weeklyTargetMin: target!, active: _active));
    } else {
      await repoOf<Goal>().upsert(g.copyWithJson({
        'title': title,
        'domain': _domain.wire,
        'weekly_target_min': target,
        'active': _active,
      }));
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text(GoalsStrings.deleteConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text(GoalsStrings.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text(GoalsStrings.delete)),
        ],
      ),
    );
    if (ok != true) return;
    await repoOf<Goal>().softDelete(widget.goal!.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.goal == null ? GoalsStrings.add : GoalsStrings.edit,
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              autofocus: widget.goal == null,
              decoration: InputDecoration(
                labelText: GoalsStrings.fieldTitle,
                errorText: _titleErr,
                border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
              ),
            ),
            const SizedBox(height: 12),
            const Text(GoalsStrings.fieldDomain),
            Wrap(spacing: 6, children: [
              for (final d in GoalDomain.values)
                ChoiceChip(label: Text(d.labelAr), selected: _domain == d, onSelected: (_) => setState(() => _domain = d)),
            ]),
            const SizedBox(height: 12),
            TextField(
              controller: _target,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: GoalsStrings.fieldTarget,
                errorText: _targetErr,
                border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(GoalsStrings.fieldActive),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
            FilledButton(onPressed: _save, child: const Text(GoalsStrings.save)),
            if (widget.goal != null)
              TextButton(
                onPressed: _delete,
                style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                child: const Text(GoalsStrings.delete),
              ),
          ],
        ),
      ),
    );
  }
}
