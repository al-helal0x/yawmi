// OWNER: Member 4. contracts/today_v2.md §4: reminders are rescheduled after a pull that changes `ideas`, and only then.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/core/sync/after_ideas_pull.dart';
import 'package:yawmi/core/sync/sync_core.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

import 'sync_core_test.dart' show FakeServer, MemoryStore;

Map<String, dynamic> _task() => Idea.create(title: 'مهمة', kind: IdeaKind.task, status: IdeaStatus.active).toJson();

void main() {
  test('a pull that changes ideas reschedules once; the same rows again do not', () async {
    final server = FakeServer()..serverWrite('ideas', _task());
    final core = SyncCore(store: MemoryStore(), remote: server);
    var calls = 0;
    final after = AfterIdeasPull(() async => calls++);

    await core.run();
    await after.run(core.pulledTables);
    expect(calls, 1);

    await core.run();
    await after.run(core.pulledTables);
    expect(calls, 1);
  });

  test('a push alone does not reschedule', () async {
    final store = MemoryStore()..putLocal('ideas', _task());
    final core = SyncCore(store: store, remote: FakeServer());
    var calls = 0;

    await core.run();
    await AfterIdeasPull(() async => calls++).run(core.pulledTables);
    expect(calls, 0);
  });

  test('the mark stays when the run ends with an error after ideas were pulled', () async {
    final rejected = _task();
    final store = MemoryStore()..putLocal('ideas', rejected);
    final server = FakeServer()
      ..serverWrite('ideas', _task())
      ..rejectIds.add(rejected['id'] as String);
    final core = SyncCore(store: store, remote: server);

    var failed = false;
    try {
      await core.run();
    } on SyncPartialFailure {
      failed = true;
    }
    expect(failed, isTrue);
    expect(core.pulledTables.contains('ideas'), isTrue);
  });

  test('a failing reschedule does not throw, and the next change runs again', () async {
    var calls = 0;
    final after = AfterIdeasPull(() async {
      calls++;
      throw StateError('no plugin');
    });
    await after.run({'ideas'});
    await after.run({'ideas'});
    await after.run({'goals'});
    expect(calls, 2);
  });
}
