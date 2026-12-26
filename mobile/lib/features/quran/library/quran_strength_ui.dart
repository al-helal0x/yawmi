// OWNER: Member 5. Name and colour of a strength category. The colour is always shown together with the name.
import 'package:flutter/material.dart';
import '../../../shared/theme.dart';
import 'quran_library_strings.dart';
import 'quran_strength.dart';

String strengthName(QuranStrength? s) => switch (s) {
      QuranStrength.solid => QuranLibraryStrings.solid,
      QuranStrength.soon => QuranLibraryStrings.soon,
      QuranStrength.weak => QuranLibraryStrings.weak,
      null => QuranLibraryStrings.none,
    };

Color strengthColor(QuranStrength? s) => switch (s) {
      QuranStrength.solid => kBrand,
      QuranStrength.soon => kBrandMid,
      QuranStrength.weak => kWarn,
      null => kTrack,
    };

/// The share of each category among [segments], by half pages; the weakest first (at the right in RTL). An empty
/// track when there is no segment.
class StrengthBar extends StatelessWidget {
  const StrengthBar(this.segments, {super.key});
  final List<SegmentStrength> segments;

  @override
  Widget build(BuildContext context) {
    final shares = <QuranStrength, int>{};
    for (final x in segments) {
      shares[x.strength] = (shares[x.strength] ?? 0) + x.segment.halves;
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: Container(
        height: 10,
        color: kTrack,
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final k in QuranStrength.values)
            if ((shares[k] ?? 0) > 0) Expanded(flex: shares[k]!, child: ColoredBox(color: strengthColor(k))),
        ]),
      ),
    );
  }
}
