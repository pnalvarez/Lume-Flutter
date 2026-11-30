import 'package:flutter_test/flutter_test.dart';
import 'package:lume/layers/domain/models/push/notification_permission.dart';
import 'package:lume/layers/domain/usecases/get_daily_teaser_status.dart';
import 'package:lume/layers/domain/usecases/get_notification_permission.dart';
import 'package:lume/layers/domain/usecases/has_seen_push_prompt.dart';
import 'package:lume/layers/domain/usecases/mark_push_prompt_seen.dart';
import 'package:lume/layers/domain/usecases/open_notification_settings.dart';
import 'package:lume/layers/domain/usecases/set_daily_teaser_enabled.dart';
import 'package:lume/layers/data/repository/push_prompt_repository.dart';
import 'package:lume/core/storage/in_memory_storage_client.dart';

import '../../../helpers/fake_push.dart';

void main() {
  late FakePushDeviceRepository repository;

  setUp(() => repository = FakePushDeviceRepository());

  group('GetDailyTeaserStatus', () {
    Future<DailyTeaserStatus> status() => GetDailyTeaserStatus(repository)();

    test('maps each OS permission', () async {
      repository.currentPermission = NotificationPermission.unsupported;
      expect(await status(), DailyTeaserStatus.unsupported);
      repository.currentPermission = NotificationPermission.denied;
      expect(await status(), DailyTeaserStatus.blockedBySystem);
      repository.currentPermission = NotificationPermission.notDetermined;
      expect(await status(), DailyTeaserStatus.disabled);
    });

    test('granted follows the server preference', () async {
      repository.currentPermission = NotificationPermission.granted;
      repository.teaserEnabled = true;
      expect(await status(), DailyTeaserStatus.enabled);
      repository.teaserEnabled = false;
      expect(await status(), DailyTeaserStatus.disabled);
    });
  });

  group('SetDailyTeaserEnabled', () {
    Future<DailyTeaserStatus> set(bool enabled) =>
        SetDailyTeaserEnabled(repository)(enabled: enabled);

    test('on, already granted: registers then stores the preference', () async {
      repository.currentPermission = NotificationPermission.granted;

      expect(await set(true), DailyTeaserStatus.enabled);
      expect(repository.events, ['register', 'teaser:true']);
    });

    test('on, never asked: shows the OS prompt first', () async {
      repository.currentPermission = NotificationPermission.notDetermined;
      repository.permissionAfterRequest = NotificationPermission.granted;

      expect(await set(true), DailyTeaserStatus.enabled);
      expect(repository.events, ['request', 'register', 'teaser:true']);
    });

    test('on, OS denies: blocked by system, nothing registered', () async {
      repository.currentPermission = NotificationPermission.notDetermined;
      repository.permissionAfterRequest = NotificationPermission.denied;

      expect(await set(true), DailyTeaserStatus.blockedBySystem);
      expect(repository.events, ['request']);
    });

    test('on, already denied: never re-prompts', () async {
      repository.currentPermission = NotificationPermission.denied;

      expect(await set(true), DailyTeaserStatus.blockedBySystem);
      expect(repository.requestCalls, 0);
    });

    test('on, registration fails: stays off', () async {
      repository.registerResult = false;

      expect(await set(true), DailyTeaserStatus.disabled);
      expect(repository.events, ['register']);
    });

    test('off stores the preference', () async {
      repository.teaserEnabled = true;

      expect(await set(false), DailyTeaserStatus.disabled);
      expect(repository.teaserEnabled, isFalse);
    });

    test('off while blocked by the system changes nothing', () async {
      repository.currentPermission = NotificationPermission.denied;

      expect(await set(false), DailyTeaserStatus.blockedBySystem);
      expect(repository.events, isEmpty);
    });

    test('unsupported platform', () async {
      repository.currentPermission = NotificationPermission.unsupported;

      expect(await set(true), DailyTeaserStatus.unsupported);
      expect(repository.events, isEmpty);
    });
  });

  test(
    'GetNotificationPermission and OpenNotificationSettings delegate',
    () async {
      repository.currentPermission = NotificationPermission.denied;

      expect(
        await GetNotificationPermission(repository)(),
        NotificationPermission.denied,
      );
      await OpenNotificationSettings(repository)();
      expect(repository.openSettingsCalls, 1);
    },
  );

  test('push prompt use cases share the persisted flag', () async {
    final repo = PushPromptRepository(InMemoryStorageClient());

    expect(await HasSeenPushPrompt(repo)(), isFalse);
    await MarkPushPromptSeen(repo)();
    expect(await HasSeenPushPrompt(repo)(), isTrue);
  });
}
