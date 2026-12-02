// OWNER: Member 5. Arabic dictation (speech_to_text). Never throws: failures return false.
import 'package:speech_to_text/speech_to_text.dart';

class VoiceCapture {
  VoiceCapture({SpeechToText? engine}) : _stt = engine ?? SpeechToText();
  final SpeechToText _stt;
  bool _ready = false;
  String? _localeId;

  bool get isListening => _stt.isListening;

  /// Starts dictation; [onWords] receives the full recognised text so far.
  /// Returns false when speech recognition/permission is unavailable.
  Future<bool> start({
    required void Function(String words, bool isFinal) onWords,
    void Function()? onStopped,
  }) async {
    try {
      if (!_ready) {
        _ready = await _stt.initialize(
          onStatus: (s) {
            if (s == 'done' || s == 'notListening') onStopped?.call();
          },
          onError: (_) => onStopped?.call(),
        );
      }
      if (!_ready) return false;
      _localeId ??= await _pickArabicLocale();
      await _stt.listen(
        localeId: _localeId,
        onResult: (r) => onWords(r.recognizedWords, r.finalResult),
      );
      return true;
    } catch (_) {
      _ready = false;
      return false;
    }
  }

  Future<void> stop() async {
    try {
      await _stt.stop();
    } catch (_) {}
  }

  Future<String> _pickArabicLocale() async {
    try {
      final locales = await _stt.locales();
      for (final l in locales) {
        if (l.localeId.toLowerCase().startsWith('ar')) return l.localeId;
      }
    } catch (_) {}
    return 'ar';
  }
}
