// OWNER: Member 5. Idea details/editing, reminder (remind_at) and convert-to-goal.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/notifications/notification_service.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import 'idea_reminders.dart';
import 'idea_text.dart';
import 'ideas_strings.dart';
import 'task_logic.dart' show dueDateAfterRemindAt, remindDateOnSave;

class IdeaDetailPage extends ConsumerStatefulWidget {
  const IdeaDetailPage({super.key, required this.id});
  final String id;
  @override
  ConsumerState<IdeaDetailPage> createState() => _IdeaDetailPageState();
}

class _IdeaDetailPageState extends ConsumerState<IdeaDetailPage> {
  Idea? _idea;
  bool _loaded = false;
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _tags = TextEditingController();
  late IdeaKind _kind;
  late IdeaStatus _status;
  int _priority = 0;
  bool _pinned = false;
  DateTime? _remindAt;
  PrayerName? _remindPrayer;
  int _remindOffset = 0;
  String? _remindDate;
  String? _prayerPreview;
  String? _titleError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _tags.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final i = await repoOf<Idea>().get(widget.id);
    if (!mounted) return;
    setState(() {
      _loaded = true;
      _idea = (i == null || i.deletedAt != null) ? null : i;
      if (_idea != null) {
        _title.text = _idea!.title;
        _body.text = _idea!.body ?? '';
        _tags.text = _idea!.tags.join('، ');
        _kind = _idea!.kind;
        _status = _idea!.status;
        _priority = _idea!.priority.clamp(0, 3);
        _pinned = _idea!.pinned;
        _remindAt = _idea!.remindAt?.toLocal();
        _remindPrayer = _idea!.remindPrayer;
        _remindOffset = _idea!.remindOffsetMin;
        _remindDate = _idea!.remindDate;
      }
    });
    _updatePrayerPreview();
  }

  Future<void> _updatePrayerPreview() async {
    final p = _remindPrayer;
    final d = _remindDate;
    if (p == null || d == null) {
      if (mounted) setState(() => _prayerPreview = null);
      return;
    }
    final at = await resolveIdeaPrayerReminder(Idea.create(title: '').copyWithJson({
      'remind_prayer': p.wire,
      'remind_offset_min': _remindOffset,
      'remind_date': d,
    }));
    if (!mounted) return;
    setState(() => _prayerPreview = at == null ? null : '${_two(at.hour)}:${_two(at.minute)}');
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  Future<void> _togglePrayerReminder(bool on) async {
    setState(() {
      if (on) {
        _remindPrayer = PrayerName.fajr;
        _remindOffset = 0;
        final t = DateTime.now().add(const Duration(days: 1));
        _remindDate ??= '${t.year.toString().padLeft(4, '0')}-${_two(t.month)}-${_two(t.day)}'; // keep an existing due date
      } else {
        _remindPrayer = null;
        _remindOffset = 0;
        if (_kind != IdeaKind.task) _remindDate = null; // a task's due date outlives its prayer anchor
        _prayerPreview = null;
      }
    });
    await _updatePrayerPreview();
  }

  Future<void> _pickPrayerDate() async {
    final now = DateTime.now();
    final initial = DateTime.tryParse(_remindDate ?? '') ?? now.add(const Duration(days: 1));
    final d = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 3),
    );
    if (d == null || !mounted) return;
    setState(() => _remindDate = '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}');
    await _updatePrayerPreview();
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _pickReminder() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _remindAt ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 3),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_remindAt ?? now.add(const Duration(hours: 1))),
    );
    if (t == null || !mounted) return;
    final at = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    if (!at.isAfter(now)) {
      _snack(IdeasStrings.reminderPast);
      return;
    }
    setState(() {
      _remindAt = at;
      // a fixed-time task also gets that day as its due date (remind_date) so it sorts as due on that day
      if (_kind == IdeaKind.task) _remindDate = dueDateAfterRemindAt(at, _remindDate);
    });
  }

  Future<Idea?> _save({bool quiet = false}) async {
    final base = _idea;
    if (base == null) return null;
    if (_title.text.trim().isEmpty) {
      setState(() => _titleError = IdeasStrings.titleRequired);
      return null;
    }
    final body = _body.text.trim();
    final updated = base.copyWithJson({
      'title': _title.text.trim(),
      'body': body.isEmpty ? null : body,
      'kind': _kind.wire,
      'status': _status.wire,
      'priority': _priority,
      'tags': parseTags(_tags.text),
      'pinned': _pinned,
      'remind_at': _remindAt?.toUtc().toIso8601String(),
      'remind_prayer': _remindPrayer?.wire,
      'remind_offset_min': _remindPrayer == null ? 0 : _remindOffset,
      // a task keeps its due date even without a prayer reminder; other kinds only use a date with a prayer
      'remind_date': remindDateOnSave(isTaskKind: _kind == IdeaKind.task, hasPrayer: _remindPrayer != null, current: _remindDate),
    });
    final saved = await repoOf<Idea>().upsert(updated);
    await _syncReminder(saved);
    await syncIdeaPrayerReminder(saved);
    if (!mounted) return saved;
    setState(() => _idea = saved);
    if (!quiet) _snack(IdeasStrings.saved);
    return saved;
  }

  Future<void> _syncReminder(Idea i) async {
    if (i.kind == IdeaKind.task) return; // a task's notifications are planned by syncTaskReminders
    try {
      await cancelReminder(i.id);
      final at = i.remindAt?.toLocal();
      if (at != null && at.isAfter(DateTime.now()) && i.status != IdeaStatus.done) {
        await scheduleReminder(id: i.id, title: IdeasStrings.reminderNotifTitle, body: i.title, at: at);
      }
    } catch (_) {}
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text(IdeasStrings.deleteConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text(IdeasStrings.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text(IdeasStrings.delete)),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await cancelReminder(widget.id);
      await cancelReminder('${widget.id}:prayer');
      await cancelTaskReminders(widget.id);
    } catch (_) {}
    await repoOf<Idea>().softDelete(widget.id);
    if (mounted) context.pop();
  }

  Future<void> _convertToGoal() async {
    final ctrl = TextEditingController(text: '60');
    final minutes = await showDialog<int>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text(IdeasStrings.convert),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: IdeasStrings.convertTarget),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text(IdeasStrings.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(c, int.tryParse(ctrl.text.trim()) ?? 60),
            child: const Text(IdeasStrings.confirm),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (minutes == null || !mounted) return;
    final saved = await _save(quiet: true);
    if (saved == null || !mounted) return;
    final goal = await repoOf<Goal>().upsert(Goal.create(
      title: saved.title,
      domain: goalDomainForIdeaKind(saved.kind),
      weeklyTargetMin: minutes < 0 ? 0 : minutes,
    ));
    await repoOf<Idea>().upsert(saved.copyWithJson({
      'status': IdeaStatus.active.wire,
      'meta': {...saved.meta, 'goal_id': goal.id},
    }));
    if (!mounted) return;
    _snack(IdeasStrings.convertDone);
    context.go('/goals');
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_idea == null) {
      return Scaffold(
        appBar: AppBar(title: const Text(IdeasStrings.detailTitle)),
        body: const Center(child: Text(IdeasStrings.notFound)),
      );
    }
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text(IdeasStrings.detailTitle),
        actions: [
          IconButton(
            tooltip: _pinned ? IdeasStrings.unpin : IdeasStrings.pin,
            icon: Icon(_pinned ? Icons.push_pin : Icons.push_pin_outlined),
            onPressed: () => setState(() => _pinned = !_pinned),
          ),
          IconButton(tooltip: IdeasStrings.delete, icon: const Icon(Icons.delete_outline), onPressed: _delete),
          TextButton(onPressed: _save, child: const Text(IdeasStrings.save)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _title,
            decoration: InputDecoration(
              labelText: IdeasStrings.fieldTitle,
              errorText: _titleError,
              border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
            ),
            onChanged: (_) {
              if (_titleError != null) setState(() => _titleError = null);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _body,
            minLines: 4,
            maxLines: 10,
            decoration: const InputDecoration(
              labelText: IdeasStrings.fieldBody,
              alignLabelWithHint: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
            ),
          ),
          if (_idea!.linkUrl != null) ...[
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.link),
              title: const Text(IdeasStrings.fieldLink),
              subtitle: SelectableText(_idea!.linkUrl!, textDirection: TextDirection.ltr),
            ),
          ],
          const SizedBox(height: 16),
          const Text(IdeasStrings.fieldKind),
          Wrap(spacing: 6, children: [
            for (final k in IdeaKind.values)
              ChoiceChip(label: Text(k.labelAr), selected: _kind == k, onSelected: (_) => setState(() => _kind = k)),
          ]),
          const SizedBox(height: 12),
          const Text(IdeasStrings.fieldStatus),
          Wrap(spacing: 6, children: [
            for (final s in IdeaStatus.values)
              ChoiceChip(label: Text(s.labelAr), selected: _status == s, onSelected: (_) => setState(() => _status = s)),
          ]),
          const SizedBox(height: 12),
          const Text(IdeasStrings.fieldPriority),
          Wrap(spacing: 6, children: [
            for (var p = 0; p < IdeasStrings.priorities.length; p++)
              ChoiceChip(
                label: Text(IdeasStrings.priorities[p]),
                selected: _priority == p,
                onSelected: (_) => setState(() => _priority = p),
              ),
          ]),
          const SizedBox(height: 12),
          TextField(
            controller: _tags,
            decoration: const InputDecoration(
              labelText: IdeasStrings.fieldTags,
              border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: Icon(Icons.alarm, color: cs.primary),
              title: Text(_remindAt == null ? IdeasStrings.reminderNone : _fmt(_remindAt!)),
              subtitle: const Text(IdeasStrings.reminder),
              onTap: _pickReminder,
              trailing: _remindAt == null
                  ? const Icon(Icons.add)
                  : IconButton(
                      tooltip: IdeasStrings.reminderClear,
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() => _remindAt = null),
                    ),
            ),
          ),
          if (_kind == IdeaKind.task) ...[
            const SizedBox(height: 12),
            Card(
              margin: EdgeInsets.zero,
              child: ListTile(
                leading: Icon(Icons.event_available, color: cs.primary),
                title: Text(_remindDate ?? IdeasStrings.taskNoDue, textDirection: TextDirection.ltr),
                subtitle: const Text(IdeasStrings.taskDue),
                onTap: _pickPrayerDate,
                trailing: _remindDate == null
                    ? const Icon(Icons.add)
                    : IconButton(
                        tooltip: IdeasStrings.taskClearDue,
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          setState(() {
                            _remindDate = null;
                            _remindPrayer = null;
                            _remindOffset = 0;
                            _prayerPreview = null;
                          });
                        },
                      ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: Icon(Icons.mosque_outlined, color: cs.primary),
                  title: const Text(IdeasStrings.prayerReminder),
                  subtitle: const Text(IdeasStrings.prayerReminderHint),
                  value: _remindPrayer != null,
                  onChanged: _togglePrayerReminder,
                ),
                if (_remindPrayer != null) ...[
                  Wrap(spacing: 6, children: [
                    for (final p in PrayerName.values)
                      ChoiceChip(
                        label: Text(p.labelAr),
                        selected: _remindPrayer == p,
                        onSelected: (_) {
                          setState(() => _remindPrayer = p);
                          _updatePrayerPreview();
                        },
                      ),
                  ]),
                  const SizedBox(height: 8),
                  Row(children: [
                    const Text(IdeasStrings.prayerOffset),
                    IconButton(
                      tooltip: IdeasStrings.offsetMinus,
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () {
                        setState(() => _remindOffset = (_remindOffset - 5).clamp(-180, 180));
                        _updatePrayerPreview();
                      },
                    ),
                    Text(_remindOffset == 0 ? '0' : '${_remindOffset > 0 ? '+' : '−'}${_remindOffset.abs()}', textDirection: TextDirection.ltr),
                    IconButton(
                      tooltip: IdeasStrings.offsetPlus,
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: () {
                        setState(() => _remindOffset = (_remindOffset + 5).clamp(-180, 180));
                        _updatePrayerPreview();
                      },
                    ),
                    const Text(IdeasStrings.minutesUnit),
                  ]),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.event),
                    title: Text(_remindDate ?? '—', textDirection: TextDirection.ltr),
                    subtitle: const Text(IdeasStrings.prayerDate),
                    onTap: _pickPrayerDate,
                  ),
                  if (_prayerPreview != null)
                    Text('${IdeasStrings.prayerResult}: $_prayerPreview  (${prayerReminderLabel(_remindPrayer!, _remindOffset)})',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: cs.primary, fontWeight: FontWeight.bold)),
                ],
              ]),
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _convertToGoal,
            icon: const Icon(Icons.flag_outlined),
            label: const Text(IdeasStrings.convert),
          ),
        ],
      ),
    );
  }

  String _fmt(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}  ${two(d.hour)}:${two(d.minute)}';
  }
}
