// OWNER: Member 5 (round L). Typing the value of one day (minutes, or a corrected count).
import 'package:flutter/material.dart';
import '../../shared/models/models.dart';
import 'habits_data.dart';
import 'habits_strings.dart';

/// One tap on a day in the list or on «اليوم»: `check` flips, `count` adds one, `minutes` asks for the number.
Future<void> tapHabit(BuildContext context, Habit habit, String date, int current) async {
  if (habit.measure == 'minutes') {
    final typed = await askValue(context, habit, current);
    if (typed != null) await changeHabitValue(habit.id, date, (_) => typed);
  } else {
    await changeHabitValue(habit.id, date, (value) => tappedValue(habit, value));
  }
}

/// The typed number, or null when the dialog is dismissed.
Future<int?> askValue(BuildContext context, Habit habit, int current) => showDialog<int>(
      context: context,
      builder: (_) => _ValueDialog(
        title: habit.measure == 'minutes' ? HabitsStrings.minutesTitle : HabitsStrings.howMany(habit.unit),
        initial: current > 0 ? current : habit.target,
      ),
    );

class _ValueDialog extends StatefulWidget {
  const _ValueDialog({required this.title, required this.initial});
  final String title;
  final int initial;

  @override
  State<_ValueDialog> createState() => _ValueDialogState();
}

class _ValueDialogState extends State<_ValueDialog> {
  late final TextEditingController _text = TextEditingController(text: '${widget.initial}');
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final value = parseWholeNumber(_text.text);
    if (value == null) {
      setState(() => _error = HabitsStrings.minutesInvalid);
    } else {
      Navigator.of(context).pop(value);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: TextField(
          controller: _text,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(errorText: _error),
          onSubmitted: (_) => _save(),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text(HabitsStrings.cancel)),
          FilledButton(onPressed: _save, child: const Text(HabitsStrings.save)),
        ],
      );
}
