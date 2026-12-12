import 'package:flutter_test/flutter_test.dart';
import 'package:lume/core/analytics/analytics.dart';
import 'package:lume/core/analytics/merge_analytics.dart';
import 'package:lume/core/analytics/merge_analytics_events.dart';
import 'package:lume/core/analytics/merge_energy_source.dart';
import 'package:lume/core/analytics/merge_exit_origin.dart';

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
  late MergeAnalytics sut;

  setUp(() {
    analytics = FakeAnalytics();
    sut = MergeAnalytics(analytics);
  });

  test('event names are the wire names of the epic', () {
    expect(MergeAnalyticsEvents.mergeOpened, 'merge_opened');
    expect(MergeAnalyticsEvents.mergeItemSpawned, 'merge_item_spawned');
    expect(MergeAnalyticsEvents.mergePerformed, 'merge_performed');
    expect(MergeAnalyticsEvents.mergeOrderCompleted, 'merge_order_completed');
    expect(MergeAnalyticsEvents.mergeEnergyEmpty, 'merge_energy_empty');
    expect(MergeAnalyticsEvents.mergeEnergyEarned, 'merge_energy_earned');
    expect(MergeAnalyticsEvents.mergeToTrail, 'merge_to_trail');
    expect(MergeAnalyticsEvents.mergeToGame, 'merge_to_game');
    expect(MergeAnalyticsEvents.mergeDiscoveryOpened, 'merge_discovery_opened');
  });

  test('event names fit the Firebase 40 character limit', () {
    const names = [
      MergeAnalyticsEvents.mergeOpened,
      MergeAnalyticsEvents.mergeItemSpawned,
      MergeAnalyticsEvents.mergePerformed,
      MergeAnalyticsEvents.mergeOrderCompleted,
      MergeAnalyticsEvents.mergeEnergyEmpty,
      MergeAnalyticsEvents.mergeEnergyEarned,
      MergeAnalyticsEvents.mergeToTrail,
      MergeAnalyticsEvents.mergeToGame,
      MergeAnalyticsEvents.mergeDiscoveryOpened,
    ];

    expect(names.every((name) => name.length <= 40), isTrue);
    expect(names.toSet().length, names.length);
  });

  test('energy sources match the server ledger sources', () {
    expect(MergeEnergySource.values.map((s) => s.wireValue), [
      'regeneration',
      'card_read',
      'submodule_completed',
      'minigame_completed',
      'daily_challenge_completed',
      'review_completed',
    ]);
  });

  test('merge_opened has no parameters', () {
    sut.mergeOpened();

    expect(analytics.events.single.name, 'merge_opened');
    expect(analytics.events.single.parameters, isNull);
  });

  test('merge_item_spawned carries the generator and the item', () {
    sut.itemSpawned(generatorId: 'easel', itemId: 'brush_1');

    expect(analytics.events.single.name, 'merge_item_spawned');
    expect(analytics.events.single.parameters, {
      'generator_id': 'easel',
      'item_id': 'brush_1',
    });
  });

  test('merge_performed carries the produced item and its level', () {
    sut.mergePerformed(itemId: 'brush_2', level: 2);

    expect(analytics.events.single.name, 'merge_performed');
    expect(analytics.events.single.parameters, {
      'item_id': 'brush_2',
      'level': 2,
    });
  });

  test('merge_order_completed carries the order and the coins', () {
    sut.orderCompleted(orderId: 'order_1', coins: 30);

    expect(analytics.events.single.name, 'merge_order_completed');
    expect(analytics.events.single.parameters, {
      'order_id': 'order_1',
      'coins': 30,
    });
  });

  test('merge_energy_empty has no parameters', () {
    sut.energyEmpty();

    expect(analytics.events.single.name, 'merge_energy_empty');
    expect(analytics.events.single.parameters, isNull);
  });

  test('merge_to_trail and merge_to_game carry the origin', () {
    sut
      ..mergeToTrail(origin: MergeExitOrigin.rechargeChecklist)
      ..mergeToGame(origin: MergeExitOrigin.discovery);

    expect(analytics.events[0].name, 'merge_to_trail');
    expect(analytics.events[0].parameters, {'origin': 'recharge_checklist'});
    expect(analytics.events[1].name, 'merge_to_game');
    expect(analytics.events[1].parameters, {'origin': 'discovery'});
  });

  test('merge_discovery_opened carries the item', () {
    sut.discoveryOpened(itemId: 'brush_3');

    expect(analytics.events.single.name, 'merge_discovery_opened');
    expect(analytics.events.single.parameters, {'item_id': 'brush_3'});
  });

  test('a failing analytics client never throws', () {
    final broken = MergeAnalytics(_ThrowingAnalytics());

    expect(broken.mergeOpened, returnsNormally);
    expect(() => broken.discoveryOpened(itemId: 'x'), returnsNormally);
  });
}
