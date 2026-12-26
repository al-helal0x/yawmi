// OWNER: Member 4. "Leaving with an unsaved edit asks first" (contracts/navigation_ui.md §5).
// A page is left in two ways: back (its PopScope) and the shell's bottom bar (a `go`, which PopScope never sees).
// Both ask here.
import 'package:flutter/material.dart';

import 'shell_strings.dart';

/// Each editor on screen registers "do I hold an unsaved edit?" and removes it in dispose.
final Set<bool Function()> unsavedChecks = {};

bool get hasUnsavedEdits => unsavedChecks.any((dirty) => dirty());

/// True when it is fine to leave.
Future<bool> confirmLeave(BuildContext context) async {
  if (!hasUnsavedEdits) return true;
  final leave = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text(ShellStrings.unsavedTitle),
      content: const Text(ShellStrings.unsavedBody),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text(ShellStrings.stay)),
        FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text(ShellStrings.leave)),
      ],
    ),
  );
  return leave == true;
}
