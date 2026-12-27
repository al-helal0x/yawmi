// OWNER: Member 5. The flowing ayahs of one surah on one page: the highlighted ayah, the long press
// (contracts/mushaf.md section 7) and the hidden words of a recitation (section 6).
// Every word is printed as written.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'mushaf_page_view.dart';
import 'mushaf_pages.dart';
import 'mushaf_recite.dart';
import 'quran_reader_strings.dart';

class MushafAyat extends StatefulWidget {
  const MushafAyat({
    super.key,
    required this.surah,
    required this.first,
    required this.ayat,
    required this.palette,
    required this.font,
    this.selected,
    this.onLongPress,
    this.recite,
    this.onReveal,
  });

  final int surah;
  final int first;

  /// The text of ayahs [first].. as displayed (without a separate basmala).
  final List<String> ayat;
  final MushafPalette palette;
  final double font;
  final AyahRef? selected;
  final ValueChanged<AyahRef>? onLongPress;

  /// null while reading.
  final ReciteSession? recite;
  final void Function(AyahRef ayah, int unit)? onReveal;

  @override
  State<MushafAyat> createState() => _MushafAyatState();
}

class _MushafAyatState extends State<MushafAyat> {
  final _presses = <AyahRef, LongPressGestureRecognizer>{};
  final _taps = <(AyahRef, int), TapGestureRecognizer>{};

  @override
  void dispose() {
    for (final r in _presses.values) {
      r.dispose();
    }
    for (final r in _taps.values) {
      r.dispose();
    }
    super.dispose();
  }

  GestureRecognizer? _press(AyahRef ayah) {
    if (widget.onLongPress == null) return null;
    return _presses.putIfAbsent(
      ayah,
      () => LongPressGestureRecognizer()..onLongPress = () => widget.onLongPress?.call(ayah),
    );
  }

  GestureRecognizer _tap(AyahRef ayah, int unit) {
    return _taps.putIfAbsent(
      (ayah, unit),
      () => TapGestureRecognizer()..onTap = () => widget.onReveal?.call(ayah, unit),
    );
  }

  /// The words of a recited ayah: a hidden one keeps its place, unseen, over a dotted line.
  List<InlineSpan> _words(AyahRef ayah, List<String> units, ReciteSession recite) {
    final line = TextStyle(
      color: Colors.transparent,
      decoration: TextDecoration.underline,
      decorationStyle: TextDecorationStyle.dotted,
      decorationColor: widget.palette.accent,
      decorationThickness: 2,
    );
    final spans = <InlineSpan>[];
    for (var i = 0; i < units.length; i++) {
      if (i > 0) {
        // the line runs on between two hidden words
        final joined = recite.isHidden(ayah, i - 1) && recite.isHidden(ayah, i);
        spans.add(TextSpan(text: ' ', style: joined ? line : null));
      }
      if (recite.isHidden(ayah, i)) {
        spans.add(TextSpan(
          text: units[i],
          style: line,
          // a screen reader must not read the hidden word
          semanticsLabel: QuranReaderStrings.hiddenWord,
          recognizer: _tap(ayah, i),
        ));
      } else {
        spans.add(TextSpan(text: units[i]));
      }
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final spans = <InlineSpan>[];
    for (var i = 0; i < widget.ayat.length; i++) {
      final ref = AyahRef(widget.surah, widget.first + i);
      final mark = ref == widget.selected ? p.highlight : null;
      final recite = widget.recite;
      final units = recite?.unitsOf(ref);
      if (recite != null && units != null) {
        spans.addAll(_words(ref, units, recite));
      } else {
        spans.add(TextSpan(text: widget.ayat[i], recognizer: _press(ref), style: TextStyle(backgroundColor: mark)));
      }
      // end-of-ayah sign with the number: a separate span, the ayah itself is untouched
      spans.add(TextSpan(
        text: ' \u06DD${arabicDigits(ref.ayah)} ',
        recognizer: _press(ref),
        style: TextStyle(color: p.accent, backgroundColor: mark),
      ));
    }
    return Text.rich(
      TextSpan(children: spans),
      style: TextStyle(fontFamily: 'AmiriQuran', fontSize: widget.font, height: 2.25, color: p.ink),
      textAlign: TextAlign.justify,
      textDirection: TextDirection.rtl,
    );
  }
}
