// OWNER: Member 5. «تأخرت» against contracts/test_vectors/late_shift.json (every case).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/today/late_shift.dart';
import 'package:yawmi/shared/enums.dart';

Map<String, dynamic> _vectors() {
  for (final p in ['../contracts/test_vectors/late_shift.json', 'contracts/test_vectors/late_shift.json']) {
    final f = File(p);
    if (f.existsSync()) return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
  }
  throw StateError('late_shift.json not found');
}

LateBlock _block(String id, int start, int end, {bool fixed = false}) =>
    LateBlock(id: id, start: start, end: end, fixed: fixed, status: EventStatus.planned);

List<List<Object>> _rows(List<LateChange> changes) => [
      for (final c in changes) [c.id, c.start, c.end],
    ];

void main() {
  final vectors = _vectors();

  test('الحد الأدنى للمدة كما في المتجهات', () {
    expect(kLateMinLen, vectors['min_len']);
  });

  group('late_shift.json', () {
    for (final raw in vectors['cases'] as List) {
      final c = raw as Map<String, dynamic>;
      test(c['name'] as String, () {
        final blocks = [
          for (final b in c['blocks'] as List)
            LateBlock(
              id: b['id'] as String,
              start: b['start'] as int,
              end: b['end'] as int,
              fixed: b['fixed'] as bool,
              status: EventStatus.fromWire(b['status'] as String),
            ),
        ];
        final r = lateShift(blocks, c['now'] as int, c['delay'] as int);
        final expected = c['expect'] as Map<String, dynamic>;
        expect(_rows(r.changes), [
          for (final e in expected['changes'] as List) [e['id'], e['start'], e['end']],
        ]);
        expect(r.noFit, expected['no_fit']);
      });
    }
  });

  group('حدود', () {
    test('عشر دقائق باقية تكفي، وتسع لا تكفي', () {
      final blocks = [_block('a', 600, 640), _block('w', 640, 670, fixed: true)];
      expect(_rows(lateShift(blocks, 600, 30).changes), [
        ['a', 630, 640],
      ]);
      final r = lateShift(blocks, 600, 31);
      expect(r.changes, isEmpty);
      expect(r.noFit, ['a']);
    });

    test('ترتيب الإدخال لا يغيّر النتيجة', () {
      final r = lateShift([_block('b', 660, 720), _block('a', 600, 660)], 610, 15);
      expect(_rows(r.changes), [
        ['a', 615, 675],
        ['b', 675, 735],
      ]);
    });

    test('لا تتعدى الكتلة منتصف الليل', () {
      final r = lateShift([_block('a', 1380, 1430)], 1380, 30);
      expect(_rows(r.changes), [
        ['a', 1410, 1440],
      ]);
    });

    test('كتلة انتهت عند «الآن» لا تُحسب', () {
      final r = lateShift([_block('a', 540, 600)], 600, 15);
      expect(r.changes, isEmpty);
      expect(r.noFit, isEmpty);
    });
  });

  test('الثابت افتراضاً', () {
    const fixedKinds = {
      BlockKind.prayer,
      BlockKind.commute,
      BlockKind.university,
      BlockKind.course,
      BlockKind.work,
      BlockKind.sleep,
    };
    for (final k in BlockKind.values) {
      expect(isFixedByDefault(kind: k, isOneOffEvent: false), fixedKinds.contains(k), reason: k.wire);
      expect(isFixedByDefault(kind: k, isOneOffEvent: true), isTrue, reason: k.wire);
    }
  });
}
