import 'package:flutter_test/flutter_test.dart';
import 'package:lume/app/navigation/merge_guard.dart';

void main() {
  test('Merge route is unreachable while the flag is off', () {
    expect(MergeGuard.allows(flagEnabled: false), isFalse);
  });

  test('Merge route opens once the flag is on', () {
    expect(MergeGuard.allows(flagEnabled: true), isTrue);
  });
}
