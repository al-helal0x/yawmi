// OWNER: Member 5. Seam: Future<void> showQuickCaptureSheet(BuildContext context)
// Local-first: saving only touches the local repo, so it works offline and is instant.
import 'package:flutter/material.dart';
import '../../shared/enums.dart';
import 'ideas_providers.dart';
import 'ideas_strings.dart';
import 'voice_capture.dart';

Future<void> showQuickCaptureSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const QuickCaptureBody(),
  );
}

class QuickCaptureBody extends StatefulWidget {
  const QuickCaptureBody({super.key});
  @override
  State<QuickCaptureBody> createState() => _QuickCaptureBodyState();
}

class _QuickCaptureBodyState extends State<QuickCaptureBody> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  final _voice = VoiceCapture();
  IdeaKind _kind = IdeaKind.other;
  bool _listening = false;
  bool _usedVoice = false;
  bool _saving = false;
  int _savedCount = 0;
  String? _message;
  String _voicePrefix = '';

  @override
  void dispose() {
    _voice.stop();
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || _ctrl.text.trim().isEmpty) return;
    setState(() => _saving = true);
    if (_listening) await _voice.stop();
    try {
      final saved = await captureIdea(
        text: _ctrl.text,
        kind: _kind,
        source: _usedVoice ? IdeaSource.voice : IdeaSource.typed,
      );
      if (!mounted) return;
      if (saved != null) {
        _ctrl.clear();
        setState(() {
          _savedCount++;
          _usedVoice = false;
          _listening = false;
          _message = IdeasStrings.captureSavedCount;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _message = IdeasStrings.captureFailed);
    } finally {
      if (mounted) {
        setState(() => _saving = false);
        _focus.requestFocus(); // stay open for the next idea
      }
    }
  }

  Future<void> _toggleMic() async {
    if (_listening) {
      await _voice.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    _voicePrefix = _ctrl.text.trim().isEmpty ? '' : '${_ctrl.text.trim()} ';
    final ok = await _voice.start(
      onWords: (words, isFinal) {
        if (!mounted) return;
        _ctrl.text = '$_voicePrefix$words';
        _ctrl.selection = TextSelection.collapsed(offset: _ctrl.text.length);
        _usedVoice = true;
      },
      onStopped: () {
        if (mounted) setState(() => _listening = false);
      },
    );
    if (!mounted) return;
    setState(() {
      _listening = ok;
      _message = ok ? IdeasStrings.micListening : IdeasStrings.micUnavailable;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(child: Text(IdeasStrings.captureTitle, style: Theme.of(context).textTheme.titleMedium)),
              if (_savedCount > 0)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: Text('$_savedCount', style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
                ),
              TextButton(onPressed: () => Navigator.of(context).maybePop(), child: const Text(IdeasStrings.captureDone)),
            ]),
            TextField(
              controller: _ctrl,
              focusNode: _focus,
              autofocus: true, // keyboard opens immediately
              minLines: 2,
              maxLines: 5,
              textInputAction: TextInputAction.newline,
              keyboardType: TextInputType.multiline,
              textDirection: TextDirection.rtl,
              decoration: InputDecoration(
                hintText: IdeasStrings.captureHint,
                border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
                suffixIcon: IconButton(
                  tooltip: _listening ? IdeasStrings.micStop : IdeasStrings.micStart,
                  icon: Icon(_listening ? Icons.stop_circle : Icons.mic, color: _listening ? cs.error : null),
                  onPressed: _toggleMic,
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                for (final k in IdeaKind.values)
                  ChoiceChip(
                    label: Text(k.labelAr),
                    selected: _kind == k,
                    onSelected: (_) => setState(() => _kind = k),
                  ),
              ],
            ),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(_message!, style: Theme.of(context).textTheme.bodySmall),
              ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _ctrl.text.trim().isEmpty || _saving ? null : _save,
              icon: const Icon(Icons.check),
              label: const Text(IdeasStrings.captureSave),
            ),
          ],
        ),
      ),
    );
  }
}
