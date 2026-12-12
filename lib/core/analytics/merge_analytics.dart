import 'package:injectable/injectable.dart';
import 'package:lume/core/analytics/analytics.dart';
import 'package:lume/core/analytics/merge_analytics_events.dart';
import 'package:lume/core/analytics/merge_analytics_params.dart';
import 'package:lume/core/analytics/merge_exit_origin.dart';

/// Typed logging for the Lume Merge funnel.
///
/// Callers never touch event names or parameter keys: this interface is the
/// single place that defines what each event carries. `merge_energy_earned`
/// has no method here because the server ledger emits it.
abstract interface class IMergeAnalytics {
  void mergeOpened();

  void itemSpawned({required String generatorId, required String itemId});

  void mergePerformed({required String itemId, required int level});

  void orderCompleted({required String orderId, required int coins});

  void energyEmpty();

  void mergeToTrail({required MergeExitOrigin origin});

  void mergeToGame({required MergeExitOrigin origin});

  void discoveryOpened({required String itemId});
}

@LazySingleton(as: IMergeAnalytics)
final class MergeAnalytics implements IMergeAnalytics {
  MergeAnalytics(this._analytics);

  final IAnalytics _analytics;

  @override
  void mergeOpened() => _log(MergeAnalyticsEvents.mergeOpened);

  @override
  void itemSpawned({required String generatorId, required String itemId}) =>
      _log(MergeAnalyticsEvents.mergeItemSpawned, {
        MergeAnalyticsParams.generatorId: generatorId,
        MergeAnalyticsParams.itemId: itemId,
      });

  @override
  void mergePerformed({required String itemId, required int level}) =>
      _log(MergeAnalyticsEvents.mergePerformed, {
        MergeAnalyticsParams.itemId: itemId,
        MergeAnalyticsParams.level: level,
      });

  @override
  void orderCompleted({required String orderId, required int coins}) =>
      _log(MergeAnalyticsEvents.mergeOrderCompleted, {
        MergeAnalyticsParams.orderId: orderId,
        MergeAnalyticsParams.coins: coins,
      });

  @override
  void energyEmpty() => _log(MergeAnalyticsEvents.mergeEnergyEmpty);

  @override
  void mergeToTrail({required MergeExitOrigin origin}) => _log(
    MergeAnalyticsEvents.mergeToTrail,
    {MergeAnalyticsParams.origin: origin.wireValue},
  );

  @override
  void mergeToGame({required MergeExitOrigin origin}) => _log(
    MergeAnalyticsEvents.mergeToGame,
    {MergeAnalyticsParams.origin: origin.wireValue},
  );

  @override
  void discoveryOpened({required String itemId}) => _log(
    MergeAnalyticsEvents.mergeDiscoveryOpened,
    {MergeAnalyticsParams.itemId: itemId},
  );

  /// Analytics must never break the feature that triggered it.
  void _log(String name, [Map<String, Object>? parameters]) {
    try {
      _analytics.logEvent(name, parameters: parameters);
    } on Object {
      // Best effort.
    }
  }
}
