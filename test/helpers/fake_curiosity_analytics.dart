import 'package:lume/core/analytics/curiosity_analytics.dart';

/// Records [ICuriosityAnalytics] calls as readable strings.
class FakeCuriosityAnalytics implements ICuriosityAnalytics {
  final calls = <String>[];

  @override
  void pushPromptShown() => calls.add('pushPromptShown');

  @override
  void pushPromptResult(PushPromptResult result) =>
      calls.add('pushPromptResult:${result.wireValue}');

  @override
  void curiosityDialogShown(String curiosityId, {bool fromCardTap = false}) =>
      calls.add('dialogShown:$curiosityId:card=$fromCardTap');

  @override
  void curiosityDialogDismissed() => calls.add('dialogDismissed');

  @override
  void curiosityCardTapped(String curiosityId) =>
      calls.add('cardTapped:$curiosityId');

  @override
  void pushReceived({int? attempt}) => calls.add('pushReceived:$attempt');

  @override
  void pushOpened({int? attempt}) => calls.add('pushOpened:$attempt');

  @override
  void pushSettingChanged({required bool enabled}) =>
      calls.add('settingChanged:$enabled');
}
