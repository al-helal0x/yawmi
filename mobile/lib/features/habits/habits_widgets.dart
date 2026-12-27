// OWNER: Member 5 (round L). Pieces shared by the habits pages.
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../shared/theme.dart';

/// '#RRGGBB' -> colour; anything else falls back to the brand colour.
Color habitColor(String? hex) {
  if (hex == null || hex.length != 7 || !hex.startsWith('#')) return kBrand;
  final rgb = int.tryParse(hex.substring(1), radix: 16);
  return rgb == null ? kBrand : Color(0xFF000000 | rgb);
}

/// Rebuilds when the app comes back: the date may have changed. The State also mixes in WidgetsBindingObserver.
mixin RefreshOnResume<T extends StatefulWidget> on State<T>, WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) setState(() {});
  }
}

/// Title row with a way back to the list.
class HabitsHeader extends StatelessWidget {
  const HabitsHeader({super.key, required this.title, this.actions = const []});
  final String title;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Row(children: [
        BackButton(
          onPressed: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              context.go('/habits');
            }
          },
        ),
        Expanded(child: Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700))),
        ...actions,
      ]);
}

class HabitsSection extends StatelessWidget {
  const HabitsSection({super.key, required this.title, this.note, required this.child});
  final String title;
  final String? note;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
              if (note != null) Text(note!, style: const TextStyle(fontSize: 12)),
            ]),
            const SizedBox(height: 8),
            child,
          ]),
        ),
      );
}

/// A row of small white cards: a figure above its label.
class HabitsTiles extends StatelessWidget {
  const HabitsTiles({super.key, required this.tiles});
  final List<({String value, String label})> tiles;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          for (final tile in tiles)
            Expanded(
              child: Card(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(children: [
                    Text(tile.value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                    Text(tile.label, style: const TextStyle(fontSize: 12)),
                  ]),
                ),
              ),
            ),
        ]),
      );
}
