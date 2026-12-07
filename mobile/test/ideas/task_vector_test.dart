// OWNER: Member 5. Rule K — runs contracts/test_vectors/tasks.json (shared with the web).
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/ideas/task_logic.dart';
import 'package:yawmi/shared/models/models.dart';

Map<String, dynamic> _vector() {
  for (final p in ['../contracts/test_vectors/tasks.json', 'contracts/test_vectors/tasks.json']) {
    final f = File(p);
    if (f.existsSync()) return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
  }
  throw StateError('tasks.json not found (run flutter test from mobile/)');
}

Idea _idea(Map<String, dynamic> j) {
  final kind = j['kind'] as String;
  return Idea.fromJson({
    'id': j['id'],
    'title': j['title'],
    // the vector calls a plain idea 'idea'; in the app every non-task kind is just "not a task"
    'kind': kind == 'task' ? 'task' : 'other',
    'status': j['status'],
    'priority': j['priority'],
    'remind_date': j['remind_date'],
    'created_at': '${j['created_at']}T00:00:00Z',
    'updated_at': '${j['created_at']}T00:00:00Z',
  });
}

void main() {
  final v = _vector();
  final today = v['today'] as String;
  final tasks = [for (final t in v['tasks'] as List) _idea(t as Map<String, dynamic>)];

  test('الترتيب: المستعجلة ثم المستحقة/المتأخرة ثم الباقي، والأحدث أولاً داخل كل مجموعة (expected_open_order)', () {
    expect(openTasks(tasks, today).map((t) => t.id).toList(), (v['expected_open_order'] as List).cast<String>());
  });

  test('المستعجلة المفتوحة = priority >= 3 (expected_urgent) وبالترتيب نفسه', () {
    expect(openTasks(tasks, today).where(isUrgent).map((t) => t.id).toList(), (v['expected_urgent'] as List).cast<String>());
  });

  test('المفتوحة inbox أو active؛ المنجزة والمؤرشفة وغير المهام مستبعدة', () {
    final open = openTasks(tasks, today).map((t) => t.id).toSet();
    expect(open.containsAll(['t1', 't2', 't3', 't4', 't5', 't9', 't10']), isTrue);
    expect(open.contains('t6'), isFalse); // done
    expect(open.contains('t7'), isFalse); // archived
    expect(open.contains('t8'), isFalse); // not a task
    expect(isOpenTask(tasks.firstWhere((t) => t.id == 't3')), isTrue); // inbox counts as open
  });

  test('المستعجلة تسبق المستحقة حتى لو لم يكن لها موعد (t9 و t1 قبل t3 المستحقة اليوم)', () {
    final ids = openTasks(tasks, today).map((t) => t.id).toList();
    expect(ids.indexOf('t9') < ids.indexOf('t3'), isTrue);
    expect(ids.indexOf('t1') < ids.indexOf('t3'), isTrue);
  });

  test('داخل المجموعة المستعجلة: الأحدث أولاً حتى لو كان الأقدم له موعد', () {
    final a = _idea({'id': 'a', 'title': 'a', 'kind': 'task', 'status': 'active', 'priority': 3, 'remind_date': '2026-12-01', 'created_at': '2026-12-01'});
    final b = _idea({'id': 'b', 'title': 'b', 'kind': 'task', 'status': 'active', 'priority': 3, 'remind_date': null, 'created_at': '2026-12-04'});
    expect(openTasks([a, b], today).map((t) => t.id).toList(), ['b', 'a']);
  });
}
