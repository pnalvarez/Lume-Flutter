import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:lume/core/analytics/analytics.dart';

/// How the user answered the notification pre-permission dialog.
enum PushPromptResult {
  /// Tapped "Permitir" and the OS prompt was accepted.
  allowed('allowed'),

  /// Tapped "Agora não".
  notNow('not_now'),

  /// Tapped "Permitir" but the OS prompt was declined (or already denied).
  systemDenied('system_denied');

  const PushPromptResult(this.wireValue);

  final String wireValue;
}

/// What made the daily curiosity dialog appear.
enum CuriositySource {
  appOpen('app_open'),
  push('push');

  const CuriositySource(this.wireValue);

  final String wireValue;
}

/// Typed logging for the Curiosity of the Day funnel.
///
/// Callers never touch event names or parameter keys: this interface is the
/// single place that defines what each event carries.
abstract interface class ICuriosityAnalytics {
  void pushPromptShown();

  void pushPromptResult(PushPromptResult result);

  /// Logs the dialog appearing and starts the `seconds_open` timer.
  ///
  /// [fromCardTap] is `true` when the user reopened it from the Home card, so
  /// it is always `app_open` even right after a push tap.
  void curiosityDialogShown(String curiosityId, {bool fromCardTap = false});

  /// Logs the dialog closing, with the time it was open. No-op when no dialog
  /// is being timed.
  void curiosityDialogDismissed();

  void curiosityCardTapped(String curiosityId);

  /// [attempt] is 1 to 3, or `null` when the payload did not carry it (the
  /// event is then logged without the parameter).
  void pushReceived({int? attempt});

  /// Logs the tap and remembers it, so the dialog that follows is attributed
  /// to `push` (see [curiosityDialogShown]).
  void pushOpened({int? attempt});

  void pushSettingChanged({required bool enabled});
}

@LazySingleton(as: ICuriosityAnalytics)
final class CuriosityAnalytics implements ICuriosityAnalytics {
  CuriosityAnalytics(IAnalytics analytics)
    : this.withClock(analytics, DateTime.now);

  /// Test seam: lets tests control time for `seconds_open` and push attribution.
  @visibleForTesting
  CuriosityAnalytics.withClock(this._analytics, this._now);

  final IAnalytics _analytics;
  final DateTime Function() _now;

  /// A push tap only explains a dialog that appears soon after it.
  static const pushAttributionWindow = Duration(seconds: 60);

  DateTime? _pushOpenedAt;
  String? _openCuriosityId;
  DateTime? _openedDialogAt;

  @override
  void pushPromptShown() => _log(AnalyticsEvents.pushPromptShown);

  @override
  void pushPromptResult(PushPromptResult result) => _log(
    AnalyticsEvents.pushPromptResult,
    {AnalyticsParams.result: result.wireValue},
  );

  @override
  void curiosityDialogShown(String curiosityId, {bool fromCardTap = false}) {
    final now = _now();
    final pushAt = _pushOpenedAt;
    final fromPush =
        !fromCardTap &&
        pushAt != null &&
        now.difference(pushAt) <= pushAttributionWindow;
    // A push explains one dialog only; the next one is an app open again.
    if (!fromCardTap) _pushOpenedAt = null;
    _openCuriosityId = curiosityId;
    _openedDialogAt = now;
    _log(AnalyticsEvents.curiosityDialogShown, {
      AnalyticsParams.curiosityId: curiosityId,
      AnalyticsParams.source:
          (fromPush ? CuriositySource.push : CuriositySource.appOpen).wireValue,
    });
  }

  @override
  void curiosityDialogDismissed() {
    final id = _openCuriosityId;
    final openedAt = _openedDialogAt;
    if (id == null || openedAt == null) return;
    _openCuriosityId = null;
    _openedDialogAt = null;
    _log(AnalyticsEvents.curiosityDialogDismissed, {
      AnalyticsParams.curiosityId: id,
      AnalyticsParams.secondsOpen: _now().difference(openedAt).inSeconds,
    });
  }

  @override
  void curiosityCardTapped(String curiosityId) => _log(
    AnalyticsEvents.curiosityCardTapped,
    {AnalyticsParams.curiosityId: curiosityId},
  );

  @override
  void pushReceived({int? attempt}) =>
      _log(AnalyticsEvents.pushReceived, _attemptParams(attempt));

  @override
  void pushOpened({int? attempt}) {
    _pushOpenedAt = _now();
    _log(AnalyticsEvents.pushOpened, _attemptParams(attempt));
  }

  @override
  void pushSettingChanged({required bool enabled}) => _log(
    AnalyticsEvents.pushSettingChanged,
    {AnalyticsParams.enabled: enabled ? 1 : 0},
  );

  static Map<String, Object> _attemptParams(int? attempt) => {
    AnalyticsParams.attempt: ?attempt,
  };

  /// Analytics must never break the feature that triggered it.
  void _log(String name, [Map<String, Object>? parameters]) {
    try {
      _analytics.logEvent(
        name,
        parameters: parameters == null || parameters.isEmpty
            ? null
            : parameters,
      );
    } on Object {
      // Best effort.
    }
  }
}
