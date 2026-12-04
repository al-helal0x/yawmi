// OWNER: Member 4. Import flow screen: preview (dry-run) -> confirm -> report.
import 'package:flutter/material.dart';

import 'backup_logic.dart';
import 'backup_service.dart';
import 'backup_strings.dart';

enum _Phase { preview, applying, report }

class ImportPreviewPage extends StatefulWidget {
  const ImportPreviewPage({super.key, required this.plan});
  final ImportPlan plan;

  @override
  State<ImportPreviewPage> createState() => _ImportPreviewPageState();
}

class _ImportPreviewPageState extends State<ImportPreviewPage> {
  _Phase _phase = _Phase.preview;
  int _done = 0;
  ImportReport? _report;

  Future<void> _confirm() async {
    setState(() {
      _phase = _Phase.applying;
      _done = 0;
    });
    final r = await applyImport(widget.plan, onProgress: (d, t) {
      if (mounted && (d % 20 == 0 || d == t)) setState(() => _done = d);
    });
    if (!mounted) return;
    setState(() {
      _report = r;
      _phase = _Phase.report;
    });
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final theme = Theme.of(context);
    final isReport = _phase == _Phase.report;
    return PopScope(
      canPop: _phase != _Phase.applying,
      child: Scaffold(
        appBar: AppBar(title: Text(isReport ? BackupStrings.reportTitle : BackupStrings.previewTitle), automaticallyImplyLeading: _phase != _Phase.applying),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_phase == _Phase.preview) ...[
              Text(BackupStrings.previewNote, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 4),
              Text(BackupStrings.mergeNote, style: theme.textTheme.bodySmall),
              const SizedBox(height: 12),
            ],
            if (_phase == _Phase.applying) ...[
              LinearProgressIndicator(value: plan.writes.isEmpty ? null : _done / plan.writes.length),
              const SizedBox(height: 8),
              Text('${BackupStrings.applying} $_done / ${plan.writes.length}'),
              const SizedBox(height: 12),
            ],
            if (isReport) ...[
              Card(
                color: _report!.failed == 0 ? theme.colorScheme.primaryContainer : theme.colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(BackupStrings.summary(plan.totalNew, plan.totalUpdated), style: theme.textTheme.titleMedium),
                    if (_report!.failed > 0) Text(BackupStrings.failedRows(_report!.failed)),
                    const SizedBox(height: 4),
                    const Text(BackupStrings.syncing),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
            ],
            _CountsTable(plan: plan),
            if (plan.warnings.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(BackupStrings.warnings, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              for (final w in plan.warnings)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.warning_amber_rounded, size: 16),
                    const SizedBox(width: 6),
                    Expanded(child: Text(describeWarning(w), style: theme.textTheme.bodySmall)),
                  ]),
                ),
            ],
            if (plan.strippedColumns.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('${BackupStrings.strippedColumns}: ${plan.strippedColumns.join('، ')}', style: theme.textTheme.bodySmall, textDirection: TextDirection.ltr),
            ],
            const SizedBox(height: 24),
            if (_phase == _Phase.preview) ...[
              FilledButton(onPressed: plan.hasChanges ? _confirm : null, child: Text(plan.hasChanges ? BackupStrings.confirm : BackupStrings.nothingToImport)),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text(BackupStrings.cancel)),
            ],
            if (isReport) FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text(BackupStrings.done)),
          ],
        ),
      ),
    );
  }
}

class _CountsTable extends StatelessWidget {
  const _CountsTable({required this.plan});
  final ImportPlan plan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    TextStyle? head = theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700);
    Widget cell(String t, {TextStyle? style}) => Expanded(child: Text(t, textAlign: TextAlign.center, style: style));
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Row(children: [
            Expanded(flex: 3, child: Text(BackupStrings.table, style: head)),
            cell(BackupStrings.colNew, style: head),
            cell(BackupStrings.colUpdated, style: head),
            cell(BackupStrings.colSkipped, style: head),
            cell(BackupStrings.colInvalid, style: head),
          ]),
          const Divider(),
          for (final e in plan.preview.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Expanded(flex: 3, child: Text(BackupStrings.tableNames[e.key] ?? e.key)),
                cell('${e.value.created}'),
                cell('${e.value.updated}'),
                cell('${e.value.skipped}'),
                cell('${e.value.invalid}', style: e.value.invalid > 0 ? TextStyle(color: theme.colorScheme.error, fontWeight: FontWeight.w700) : null),
              ]),
            ),
        ]),
      ),
    );
  }
}
