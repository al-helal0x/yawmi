// OWNER: Member 5. Create/edit a day's entry: text + mood + energy + optional voice note.
import 'package:flutter/material.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import 'journal_audio.dart';
import 'journal_providers.dart';
import 'journal_strings.dart';

Future<void> showJournalEditor(BuildContext context, {JournalEntry? entry, String? date}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => JournalEditor(entry: entry, date: date ?? entry?.entryDate ?? todayIso()),
  );
}

class JournalEditor extends StatefulWidget {
  const JournalEditor({super.key, this.entry, required this.date});
  final JournalEntry? entry;
  final String date;
  @override
  State<JournalEditor> createState() => _JournalEditorState();
}

class _JournalEditorState extends State<JournalEditor> {
  late final JournalEntry _draft = widget.entry ?? JournalEntry.create(entryDate: widget.date);
  late final TextEditingController _body = TextEditingController(text: _draft.body);
  final _recorder = JournalRecorder();
  late int? _mood = _draft.mood;
  late int? _energy = _draft.energy;
  late String? _audio = _draft.audioPath;
  bool _recording = false;
  bool _saving = false;
  String? _message;

  @override
  void dispose() {
    _body.dispose();
    _recorder.dispose();
    super.dispose();
  }

  Future<void> _toggleRecord() async {
    if (_recording) {
      final p = await _recorder.stop();
      if (!mounted) return;
      setState(() {
        _recording = false;
        if (p != null) _audio = p;
      });
      return;
    }
    final err = await _recorder.start(_draft.id);
    if (!mounted) return;
    setState(() {
      _recording = err == null;
      _message = err == 'denied'
          ? JournalStrings.micDenied
          : err == 'failed'
              ? JournalStrings.recordFailed
              : null;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_recording) {
      final p = await _recorder.stop();
      if (p != null) _audio = p;
      _recording = false;
    }
    final body = _body.text.trim();
    if (body.isEmpty && _mood == null && _energy == null && _audio == null) {
      setState(() => _message = JournalStrings.nothingToSave);
      return;
    }
    setState(() => _saving = true);
    try {
      var audioPath = _audio;
      if (isLocalAudioPath(audioPath)) {
        final remote = await uploadJournalAudio(entryId: _draft.id, localPath: audioPath!);
        if (remote != null) audioPath = remote; // demo / offline: keep the local path
      }
      await repoOf<JournalEntry>().upsert(_draft.copyWithJson({
        'body': body,
        'mood': _mood,
        'energy': _energy,
        'audio_path': audioPath,
      }));
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text(JournalStrings.deleteConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text(JournalStrings.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text(JournalStrings.delete)),
        ],
      ),
    );
    if (ok != true) return;
    await repoOf<JournalEntry>().softDelete(_draft.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              Expanded(
                child: Text(
                  '${widget.entry == null ? JournalStrings.editorNew : JournalStrings.editorEdit} — ${JournalStrings.dateLabel(widget.date)}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (widget.entry != null)
                IconButton(tooltip: JournalStrings.delete, icon: const Icon(Icons.delete_outline), onPressed: _delete),
            ]),
            const SizedBox(height: 8),
            TextField(
              controller: _body,
              minLines: 5,
              maxLines: 12,
              textDirection: TextDirection.rtl,
              decoration: const InputDecoration(
                hintText: JournalStrings.bodyHint,
                border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
              ),
            ),
            const SizedBox(height: 12),
            const Text(JournalStrings.mood),
            Wrap(spacing: 6, children: [
              for (var i = 1; i <= 5; i++)
                ChoiceChip(
                  label: Text(JournalStrings.moods[i - 1], style: const TextStyle(fontSize: 20)),
                  selected: _mood == i,
                  onSelected: (s) => setState(() => _mood = s ? i : null),
                ),
            ]),
            const SizedBox(height: 8),
            const Text(JournalStrings.energy),
            Wrap(spacing: 6, children: [
              for (var i = 1; i <= 5; i++)
                ChoiceChip(
                  label: Text('$i · ${JournalStrings.energyLevels[i - 1]}'),
                  selected: _energy == i,
                  onSelected: (s) => setState(() => _energy = s ? i : null),
                ),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              OutlinedButton.icon(
                onPressed: _toggleRecord,
                icon: Icon(_recording ? Icons.stop_circle : Icons.mic, color: _recording ? cs.error : null),
                label: Text(_recording ? JournalStrings.stopRecording : JournalStrings.record),
              ),
              const SizedBox(width: 8),
              if (_recording) const Text(JournalStrings.recording),
              if (!_recording && _audio != null) ...[
                const Icon(Icons.check_circle_outline, size: 18),
                const SizedBox(width: 4),
                const Flexible(child: Text(JournalStrings.hasAudio)),
                IconButton(
                  tooltip: JournalStrings.removeAudio,
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => setState(() => _audio = null),
                ),
              ],
            ]),
            if (!_recording && isLocalAudioPath(_audio))
              Text(JournalStrings.audioLocalOnly, style: Theme.of(context).textTheme.bodySmall),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(_message!, style: TextStyle(color: cs.error)),
              ),
            const SizedBox(height: 12),
            FilledButton(onPressed: _saving ? null : _save, child: const Text(JournalStrings.save)),
          ],
        ),
      ),
    );
  }
}
