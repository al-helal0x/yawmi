// OWNER: Member 4. The ward card of the today page (contracts/quran_ui.md §5). Hidden while the feature is off.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../quran/ward/quran_ward_logic.dart';
import '../quran/ward/quran_ward_providers.dart';
import '../quran/ward/quran_ward_strings.dart';

class QuranWardCard extends ConsumerStatefulWidget {
  const QuranWardCard({super.key, this.heading});

  /// A section title drawn inside the card («يحتاجك اليوم»).
  final String? heading;

  @override
  ConsumerState<QuranWardCard> createState() => _QuranWardCardState();
}

class _QuranWardCardState extends ConsumerState<QuranWardCard> with QuranTodayState {
  @override
  Widget build(BuildContext context) {
    final day = ref.watch(quranWardProvider(today)).valueOrNull;
    if (day == null) return const SizedBox.shrink(); // off, loading or unreadable

    final sections = <(String, List<WardItem>)>[
      (QuranWardStrings.near, day.near),
      (QuranWardStrings.block, day.block),
      (QuranWardStrings.prompts, day.prompts),
    ];
    final route = day.hasSegments ? '/quran/today' : '/quran';

    final heading = widget.heading;
    final row = ListTile(
        title: const Text(QuranWardStrings.cardTitle, style: TextStyle(fontSize: 15)),
        subtitle: !day.hasSegments
            ? const Text(QuranWardStrings.addMemorised)
            : day.isListEmpty
                ? const Text(QuranWardStrings.nothingToday)
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final s in sections)
                      if (s.$2.isNotEmpty) Text(QuranWardStrings.cardSection(s.$1, doneCount(s.$2), s.$2.length)),
                  ]),
        trailing: const Icon(Icons.chevron_left),
        onTap: () => context.go(route),
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (heading != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Text(heading, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
        row,
      ]),
    );
  }
}
