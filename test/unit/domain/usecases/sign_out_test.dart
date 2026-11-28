import 'package:flutter_test/flutter_test.dart';
import 'package:lume/layers/domain/repository/auth_repository.dart';
import 'package:lume/layers/domain/usecases/sign_out.dart';

import '../../../helpers/fake_push.dart';

class _AuthRepository implements IAuthRepository {
  _AuthRepository(this.events);

  final List<String> events;

  Object? signOutError;

  @override
  Future<void> signOut() async {
    events.add('signOut');
    final error = signOutError;
    if (error != null) throw error;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('removes the push token before ending the session', () async {
    final push = FakePushDeviceRepository();

    await SignOut(_AuthRepository(push.events), push)();

    expect(push.events, ['unregister', 'signOut']);
  });

  test('still signs out when push cleanup fails', () async {
    final push = FakePushDeviceRepository()..unregisterError = Exception('x');

    await SignOut(_AuthRepository(push.events), push)();

    expect(push.events, ['unregister', 'signOut']);
  });

  test(
    're-allows push registration and rethrows when sign-out fails',
    () async {
      final push = FakePushDeviceRepository();
      final auth = _AuthRepository(push.events)
        ..signOutError = Exception('net');

      await expectLater(SignOut(auth, push)(), throwsException);

      expect(push.events, ['unregister', 'signOut', 'cancelSignOut']);
    },
  );

  test('does not cancel the sign-out guard when sign-out succeeds', () async {
    final push = FakePushDeviceRepository();

    await SignOut(_AuthRepository(push.events), push)();

    expect(push.cancelSignOutCalls, 0);
  });
}
