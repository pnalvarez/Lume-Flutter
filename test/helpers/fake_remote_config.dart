import 'package:lume/core/remote_config/remote_config.dart';

/// Minimal [IRemoteConfig] with a mutable Curiosity of the Day flag.
final class FakeRemoteConfig implements IRemoteConfig {
  FakeRemoteConfig({this.dailyCuriosity = true});

  bool dailyCuriosity;

  @override
  bool get dailyCuriosityEnabled => dailyCuriosity;

  @override
  bool get lumeMergeEnabled => false;

  @override
  bool get arcadeEnabled => true;

  @override
  bool get achievementsEnabled => false;

  @override
  String get achievementsFilterLayout => 'chips';

  @override
  Set<String> get enabledGameSlugs =>
      RemoteConfigDefaults.enabledGameSlugsDefault;

  @override
  Map<String, Object> get debugOverrides => const {};

  @override
  bool getBool(String key, {required bool defaultValue}) => defaultValue;

  @override
  String getString(String key, {required String defaultValue}) => defaultValue;

  @override
  Future<void> refresh() async {}

  @override
  Future<void> syncAccountId(String? accountId) async {}

  @override
  void setDebugOverride(String key, Object? value) {}
}
