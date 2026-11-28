import 'package:flutter_test/flutter_test.dart';
import 'package:lume/layers/presentation/shared/blocking_overlay_gate.dart';

void main() {
  tearDown(BlockingOverlayGate.reset);

  test('completes immediately when idle', () async {
    await BlockingOverlayGate.waitUntilIdle();
  });

  test('waits until every active overlay exits', () async {
    BlockingOverlayGate.enter();
    BlockingOverlayGate.enter();
    var done = false;
    final future = BlockingOverlayGate.waitUntilIdle().then((_) => done = true);

    BlockingOverlayGate.exit();
    await Future<void>.delayed(Duration.zero);
    expect(done, isFalse);

    BlockingOverlayGate.exit();
    await future;
    expect(done, isTrue);
  });
}
