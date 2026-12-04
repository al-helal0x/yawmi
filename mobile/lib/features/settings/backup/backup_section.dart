// OWNER: Member 4. Settings -> "النسخ الاحتياطي والبيانات": export JSON / CSV, import with preview -> confirm -> report.
import 'package:flutter/material.dart';

import '../../../shared/registry.dart';
import 'backup_logic.dart';
import 'backup_service.dart';
import 'backup_strings.dart';
import 'import_preview_page.dart';

class BackupSection extends StatefulWidget {
  const BackupSection({super.key});
  @override
  State<BackupSection> createState() => _BackupSectionState();
}

class _BackupSectionState extends State<BackupSection> {
  bool _busy = false;
  bool _includeSettings = false;

  void _snack(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _run(Future<void> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await job();
    } on BackupException catch (e) {
      _snack(e.message);
    } catch (_) {
      _snack(BackupStrings.exportFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportJson() => _run(() async {
        await exportBackupJson();
        _snack(BackupStrings.exportDone);
      });

  Future<void> _exportCsv() async {
    final table = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          const ListTile(title: Text(BackupStrings.pickTable)),
          for (final t in kSyncTables) ListTile(title: Text(BackupStrings.tableNames[t] ?? t), onTap: () => Navigator.of(ctx).pop(t)),
        ]),
      ),
    );
    if (table == null) return;
    await _run(() async {
      final ok = await exportTableCsv(table);
      _snack(ok ? BackupStrings.exportDone : BackupStrings.emptyTable);
    });
  }

  Future<void> _import() => _run(() async {
        final file = await pickBackupFile();
        if (file == null) return;
        final plan = await planFromFile(file, includeSettings: _includeSettings);
        if (!mounted) return;
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ImportPreviewPage(plan: plan)));
      });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 6),
        child: Text(BackupStrings.section, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      ),
      Text(BackupStrings.hint, style: theme.textTheme.bodySmall),
      const SizedBox(height: 10),
      FilledButton.tonalIcon(
        onPressed: _busy ? null : _exportJson,
        icon: _busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.ios_share),
        label: const Text(BackupStrings.exportJson),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(onPressed: _busy ? null : _exportCsv, icon: const Icon(Icons.table_chart_outlined), label: const Text(BackupStrings.exportCsv)),
      const SizedBox(height: 8),
      OutlinedButton.icon(onPressed: _busy ? null : _import, icon: const Icon(Icons.file_open_outlined), label: const Text(BackupStrings.import)),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        title: const Text(BackupStrings.includeSettings),
        subtitle: const Text(BackupStrings.includeSettingsHint),
        value: _includeSettings,
        onChanged: (v) => setState(() => _includeSettings = v ?? false),
      ),
    ]);
  }
}
