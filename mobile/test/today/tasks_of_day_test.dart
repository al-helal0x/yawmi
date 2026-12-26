// OWNER: Member 5 (round K). tasksOfDay against contracts/test_vectors/day_tasks.json.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/today/tasks_of_day.dart';
import 'package:yawmi/shared/models/models.dart';

/// The vector marks a deleted row with `deleted: true`; the model has `deleted_at`.
/// Its non-task row has kind `idea`, which is not an `idea_kind` value: it is read as `other`.
Idea _task(Map<String, dynamic> j) => Idea.fromJson({
      ...j,
      'title': j['id'],
      'kind': j['kind'] == 'idea' ? 'other' : j['kind'],
      'deleted_at': j['deleted'] == true ? j['updated_at'] : null,
    });

void main() {
  final file = File('../contracts/test_vectors/day_tasks.json');
  final vectors = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  final tasks = <Idea>[
    for (final j in vectors['tasks'] as List) _task(j as Map<String, dynamic>),
  ];

  for (final c in vectors['cases'] as List) {
    final m = c as Map<String, dynamic>;
    test(m['name'] as String, () {
      final r = tasksOfDay(tasks, m['day'] as String, m['today'] as String);
      final expected = m['expected'] as Map<String, dynamic>;
      expect([for (final t in r.open) t.id], expected['open']);
      expect([for (final d in r.done) {'id': d.task.id, 'early': d.early}], expected['done']);
    });
  }
}
