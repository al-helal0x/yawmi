import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/settings/settings_logic.dart';

void main() {
  test('syncReasonText: null and empty give null', () {
    expect(syncReasonText(null), isNull);
    expect(syncReasonText('   \n '), isNull);
  });

  test('syncReasonText masks ids and tokens, collapses whitespace', () {
    const id = '3f2504e0-4f89-11d3-9a0c-0305e82c3301';
    final r = syncReasonText('PostgrestException(message: row  $id\n failed, code: 42501) eyJhbGciOiJIUzI1NiJ9.abcdefghijk.lmnopqrst')!;
    expect(r.contains(id), isFalse);
    expect(r.contains('eyJ'), isFalse);
    expect(r, contains('<id>'));
    expect(r, contains('<token>'));
    expect(r, contains('code: 42501'));
    expect(r.contains('\n'), isFalse);
  });

  test('syncReasonText cuts long text to 400 characters plus an ellipsis', () {
    final r = syncReasonText('x' * 1000)!;
    expect(r.length, 401);
    expect(r.endsWith('…'), isTrue);
  });
}
