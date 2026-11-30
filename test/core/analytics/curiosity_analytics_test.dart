import 'package:flutter_test/flutter_test.dart';
import 'package:lume/core/analytics/analytics.dart';
import 'package:lume/core/analytics/curiosity_analytics.dart';

import '../../helpers/fake_analytics.dart';

class _ThrowingAnalytics implements IAnalytics {
  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) {
    throw StateError('analytics down');
  }

  @override
  Future<void> setUserId(String? userId) async {}
}

void main() {
  late FakeAnalytics analytics;
  late DateTime now;
  late CuriosityAnalytics sut;

  setUp(() {
    analytics = FakeAnalytics();
    now = DateTime(2026, 11, 29, 10);
    sut = CuriosityAnalytics.withClock(analytics, () => now);
  });

  Iterable<Object?> sources() => analytics.events
      .where((e) => e.name == 'curiosity_dialog_shown')
      .map((e) => e.parameters?['source']);

  test('push_prompt_shown has no parameters', () {
    sut.pushPromptShown();

    expect(analytics.events.single.name, 'push_prompt_shown');
    expect(analytics.events.single.parameters, isNull);
  });

  test('push_prompt_result carries allowed / not_now / system_denied', () {
    PushPromptResult.values.forEach(sut.pushPromptResult);

    expect(analytics.events.map((e) => e.name).toSet(), {'push_prompt_result'});
    expect(analytics.events.map((e) => e.parameters), [
      {'result': 'allowed'},
      {'result': 'not_now'},
      {'result': 'system_denied'},
    ]);
  });

  test('curiosity_card_tapped carries the curiosity id', () {
    sut.curiosityCardTapped('c1');

    expect(analytics.events.single.name, 'curiosity_card_tapped');
    expect(analytics.events.single.parameters, {'curiosity_id': 'c1'});
  });

  test('push_setting_changed carries enabled as 1 / 0', () {
    sut
      ..pushSettingChanged(enabled: true)
      ..pushSettingChanged(enabled: false);

    expect(analytics.events.map((e) => e.name).toSet(), {
      'push_setting_changed',
    });
    expect(analytics.events.map((e) => e.parameters), [
      {'enabled': 1},
      {'enabled': 0},
    ]);
  });

  group('push_received / push_opened', () {
    test('carry the attempt', () {
      sut
        ..pushReceived(attempt: 1)
        ..pushOpened(attempt: 3);

      expect(analytics.events[0].name, 'push_received');
      expect(analytics.events[0].parameters, {'attempt': 1});
      expect(analytics.events[1].name, 'push_opened');
      expect(analytics.events[1].parameters, {'attempt': 3});
    });

    test('omit the parameter when the payload had no attempt', () {
      sut.pushReceived();

      expect(analytics.events.single.parameters, isNull);
    });
  });

  group('curiosity dialog', () {
    test('shown is an app_open by default', () {
      sut.curiosityDialogShown('c1');

      expect(analytics.events.single.name, 'curiosity_dialog_shown');
      expect(analytics.events.single.parameters, {
        'curiosity_id': 'c1',
        'source': 'app_open',
      });
    });

    test('shown right after a push tap is attributed to the push, once', () {
      sut.pushOpened(attempt: 2);
      now = now.add(const Duration(seconds: 5));
      sut
        ..curiosityDialogShown('c1')
        ..curiosityDialogShown('c1');

      expect(sources(), ['push', 'app_open']);
    });

    test('a push tap too long ago no longer explains the dialog', () {
      sut.pushOpened(attempt: 1);
      now = now.add(
        CuriosityAnalytics.pushAttributionWindow + const Duration(seconds: 1),
      );
      sut.curiosityDialogShown('c1');

      expect(sources(), ['app_open']);
    });

    test('a card tap is always an app_open and keeps the push attribution', () {
      sut
        ..pushOpened(attempt: 1)
        ..curiosityDialogShown('c1', fromCardTap: true)
        ..curiosityDialogShown('c1');

      expect(sources(), ['app_open', 'push']);
    });

    test('dismissed reports whole seconds open, once', () {
      sut.curiosityDialogShown('c1');
      now = now.add(const Duration(milliseconds: 12900));
      sut
        ..curiosityDialogDismissed()
        ..curiosityDialogDismissed();

      final dismissed = analytics.events.where(
        (e) => e.name == 'curiosity_dialog_dismissed',
      );
      expect(dismissed, hasLength(1));
      expect(dismissed.single.parameters, {
        'curiosity_id': 'c1',
        'seconds_open': 12,
      });
    });

    test('dismissed without a shown dialog logs nothing', () {
      sut.curiosityDialogDismissed();

      expect(analytics.events, isEmpty);
    });
  });

  test('a failing analytics client never throws into the caller', () {
    final failing = CuriosityAnalytics.withClock(
      _ThrowingAnalytics(),
      () => now,
    );

    expect(failing.pushPromptShown, returnsNormally);
    expect(() => failing.pushOpened(attempt: 1), returnsNormally);
  });
}
