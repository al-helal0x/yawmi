// OWNER: Member 5. Options of one ayah (contracts/mushaf.md section 7, design/screens/quran/ayah-night.png).
import 'package:flutter/material.dart';
import 'mushaf_page_view.dart';
import 'quran_reader_strings.dart';

enum AyahAction { mark, recite, copy }

/// Returns the chosen action, or null when the sheet is dismissed.
Future<AyahAction?> showAyahSheet(
  BuildContext context, {
  required MushafPalette palette,
  required String title,
  required bool marked,
}) {
  Widget option(BuildContext sheet, AyahAction action, String label) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: TextButton(
        style: TextButton.styleFrom(
          minimumSize: const Size(44, 48),
          alignment: AlignmentDirectional.centerStart,
          backgroundColor: palette.control,
          foregroundColor: palette.ink,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        onPressed: () => Navigator.pop(sheet, action),
        child: Text(label),
      ),
    );
  }

  return showModalBottomSheet<AyahAction>(
    context: context,
    backgroundColor: palette.bar,
    // the page stays readable, with the chosen ayah highlighted
    barrierColor: Colors.transparent,
    elevation: 8,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheet) => Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: palette.ink)),
              const SizedBox(height: 4),
              option(sheet, AyahAction.mark, marked ? QuranReaderStrings.removeMark : QuranReaderStrings.markHere),
              option(sheet, AyahAction.recite, QuranReaderStrings.reciteFrom),
              option(sheet, AyahAction.copy, QuranReaderStrings.copyAyah),
            ],
          ),
        ),
      ),
    ),
  );
}
