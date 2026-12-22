// OWNER: Member 4. The "الوضع الميداني" switch (contracts/phase4_field.md §2): writes `user_settings.field_mode` on the newest
// settings row, the same way the prayer section writes `prayer_settings`.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../schedule/field/field_strings.dart';
import '../schedule/field/field_writer.dart' show withFieldMode;
import 'settings_providers.dart';

class FieldModeSection extends ConsumerStatefulWidget {
  const FieldModeSection({super.key});

  @override
  ConsumerState<FieldModeSection> createState() => _FieldModeSectionState();
}

class _FieldModeSectionState extends ConsumerState<FieldModeSection> {
  bool _busy = false;

  Future<void> _set(bool on) async {
    setState(() => _busy = true);
    try {
      final repo = repoOf<UserSettings>();
      await repo.upsert(withFieldMode(await repo.list(), on)); // reads the newest row first, then writes
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(FieldStrings.saveRetry)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final on = ref.watch(userSettingsProvider).valueOrNull?.fieldMode ?? false;
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text(FieldStrings.fieldMode),
      subtitle: const Text(FieldStrings.fieldModeHint),
      value: on,
      onChanged: _busy ? null : _set,
    );
  }
}
