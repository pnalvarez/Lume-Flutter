import 'package:flutter_test/flutter_test.dart';
import 'package:lume/core/auth/auth_session.dart';
import 'package:lume/core/config/app_config.dart';
import 'package:lume/core/storage/cache_keys.dart';
import 'package:lume/core/storage/in_memory_storage_client.dart';
import 'package:lume/core/storage/prefs_keys.dart';
import 'package:lume/layers/data/datasource/auth_data_source.dart';
import 'package:lume/layers/data/repository/auth_repository.dart';
import 'package:lume/layers/domain/models/auth/auth_session.dart';

import '../../../helpers/fake_auth_session_provider.dart';

class _FakeAuthDataSource implements IAuthDataSource {
  _FakeAuthDataSource();

  @override
  AuthSessionSnapshot? currentSession;

  var signOutCount = 0;
  Object? signOutError;
  AuthSignUpSnapshot? nextSignUp;
  AuthSessionSnapshot? nextSignIn;
  String? lastEmailRedirectTo;
  String? lastRecoveryRedirectTo;

  @override
  Future<AuthSessionSnapshot?> restoreSession() async => currentSession;

  @override
  Future<AuthSessionSnapshot> signIn({
    required String email,
    required String password,
  }) async {
    return nextSignIn!;
  }

  @override
  Future<AuthSignUpSnapshot> signUp({
    required String email,
    required String password,
    required String emailRedirectTo,
  }) async {
    lastEmailRedirectTo = emailRedirectTo;
    return nextSignUp!;
  }

  @override
  Future<void> signOut() async {
    final error = signOutError;
    if (error != null) throw error;
    signOutCount += 1;
    currentSession = null;
  }

  @override
  Future<void> resendSignupEmail({
    required String email,
    required String emailRedirectTo,
  }) async {
    lastEmailRedirectTo = emailRedirectTo;
  }

  @override
  Future<void> resetPasswordForEmail({
    required String email,
    required String redirectTo,
  }) async {
    lastRecoveryRedirectTo = redirectTo;
  }

  @override
  Future<void> updatePassword({required String password}) async {}
}

void main() {
  const snapshot = AuthSessionSnapshot(
    accessToken: 'jwt',
    userId: 'user-1',
    email: 'ada@example.com',
    isEmailConfirmed: true,
  );

  const config = AppConfig(
    supabaseUrl: 'https://example.supabase.co',
    supabaseAnonKey: 'anon',
  );

  late _FakeAuthDataSource dataSource;
  late FakeAuthSessionProvider session;
  late InMemoryStorageClient storage;
  late AuthRepository sut;

  setUp(() {
    dataSource = _FakeAuthDataSource();
    session = FakeAuthSessionProvider(session: snapshot);
    storage = InMemoryStorageClient();
    sut = AuthRepository(dataSource, session, config, storage);
  });

  test('currentSession maps the provider snapshot to domain', () {
    final domain = sut.currentSession;
    expect(domain, isA<AuthSession>());
    expect(domain!.user.id, 'user-1');
    expect(domain.user.isEmailConfirmed, isTrue);
    expect(domain.isPasswordRecovery, isFalse);
  });

  test('unconfirmed sign-up signs out leftover session', () async {
    dataSource.nextSignUp = AuthSignUpSnapshot(
      session: snapshot.copyWith(isEmailConfirmed: false),
      email: 'ada@example.com',
      isEmailConfirmed: false,
    );

    final result = await sut.signUp(
      email: 'ada@example.com',
      password: 'secret1',
    );

    expect(result.needsEmailConfirmation, isTrue);
    expect(result.session, isNull);
    expect(dataSource.signOutCount, 1);
    expect(dataSource.lastEmailRedirectTo, AppConfig.defaultAuthCallbackUrl);
  });

  test('confirmed sign-up keeps the session', () async {
    dataSource.nextSignUp = const AuthSignUpSnapshot(
      session: snapshot,
      email: 'ada@example.com',
      isEmailConfirmed: true,
    );

    final result = await sut.signUp(
      email: 'ada@example.com',
      password: 'secret1',
    );

    expect(result.needsEmailConfirmation, isFalse);
    expect(result.session?.user.id, 'user-1');
    expect(dataSource.signOutCount, 0);
  });

  test('requestPasswordRecovery uses the recovery deep link', () async {
    await sut.requestPasswordRecovery(email: 'ada@example.com');
    expect(
      dataSource.lastRecoveryRedirectTo,
      AppConfig.defaultPasswordRecoveryUrl,
    );
  });

  test('signIn clears a stale password-recovery flag', () async {
    session.isPasswordRecovery = true;
    dataSource.nextSignIn = snapshot;
    dataSource.currentSession = snapshot;

    final domain = await sut.signIn(
      email: 'ada@example.com',
      password: 'secret1',
    );

    expect(session.isPasswordRecovery, isFalse);
    expect(domain.isPasswordRecovery, isFalse);
    expect(domain.user.id, 'user-1');
  });

  test('signOut clears cached data but keeps device-level prefs', () async {
    await storage.write(CacheKeys.profile, '{"id":"user-1"}');
    await storage.write(CacheKeys.submoduleGames(7), '[]');
    await storage.write(PrefsKeys.onboardingSeen, '1');
    await storage.write(PrefsKeys.pushPromptShown, '1');

    await sut.signOut();

    expect(dataSource.signOutCount, 1);
    expect(await storage.containsKey(CacheKeys.profile), isFalse);
    expect(await storage.containsKey(CacheKeys.submoduleGames(7)), isFalse);
    expect(await storage.read(PrefsKeys.onboardingSeen), '1');
    expect(await storage.read(PrefsKeys.pushPromptShown), '1');
  });

  test('another user never sees the previous user cache', () async {
    await storage.write(CacheKeys.profile, '{"id":"user-1"}');
    await storage.write(CacheKeys.hubGames, '[1]');
    await sut.signOut();

    const other = AuthSessionSnapshot(
      accessToken: 'jwt-2',
      userId: 'user-2',
      email: 'grace@example.com',
      isEmailConfirmed: true,
    );
    dataSource
      ..nextSignIn = other
      ..currentSession = other;
    session.session = other;
    await sut.signIn(email: 'grace@example.com', password: 'secret1');

    expect(await storage.read(CacheKeys.profile), isNull);
    expect(await storage.read(CacheKeys.hubGames), isNull);
  });

  test('signOut keeps the cache when the auth service fails', () async {
    await storage.write(CacheKeys.profile, '{"id":"user-1"}');
    dataSource.signOutError = Exception('offline');

    await expectLater(sut.signOut(), throwsException);

    expect(await storage.containsKey(CacheKeys.profile), isTrue);
  });
}

extension on AuthSessionSnapshot {
  AuthSessionSnapshot copyWith({bool? isEmailConfirmed}) {
    return AuthSessionSnapshot(
      accessToken: accessToken,
      userId: userId,
      email: email,
      isEmailConfirmed: isEmailConfirmed ?? this.isEmailConfirmed,
    );
  }
}
