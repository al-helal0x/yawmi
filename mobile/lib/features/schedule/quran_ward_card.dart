// OWNER: Member 4. The ward card of the today page (contracts/quran_ui.md §5). Hidden while the feature is off.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/theme.dart';
import '../quran/ward/quran_ward_logic.dart';
import '../quran/ward/quran_ward_providers.dart';
import '../quran/ward/quran_ward_strings.dart';

class QuranWardCard extends ConsumerStatefulWidget {
  const QuranWardCard({super.key});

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

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: const Icon(Icons.auto_stories_outlined, color: kBrand),
        title: const Text(QuranWardStrings.cardTitle, style: TextStyle(fontWeight: FontWeight.w700)),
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
      ),
    );
  }
}
