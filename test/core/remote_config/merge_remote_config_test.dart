import 'package:flutter_test/flutter_test.dart';
import 'package:lume/core/remote_config/merge_remote_config.dart';
import 'package:lume/core/remote_config/remote_config.dart';

void main() {
  test('keys are snake_case and unique', () {
    final keys = MergeRemoteConfigDefaults.values.keys.toList();

    expect(keys.toSet().length, keys.length);
    expect(keys.every((key) => key.startsWith('merge_energy_')), isTrue);
    expect(MergeRemoteConfigKeys.energyCap, 'merge_energy_cap');
  });

  test('defaults mirror merge_energy_config() on the server', () {
    final config = NoOpRemoteConfig();

    expect(readMergeTunable(config, MergeRemoteConfigKeys.energyCap), 100);
    expect(
      readMergeTunable(config, MergeRemoteConfigKeys.energyRegenSeconds),
      120,
    );
    expect(readMergeTunable(config, MergeRemoteConfigKeys.energySpawnCost), 1);
    expect(
      readMergeTunable(config, MergeRemoteConfigKeys.energyCardReadAmount),
      2,
    );
    expect(
      readMergeTunable(config, MergeRemoteConfigKeys.energySubmoduleAmount),
      10,
    );
    expect(
      readMergeTunable(config, MergeRemoteConfigKeys.energyMinigameAmount),
      5,
    );
    expect(
      readMergeTunable(
        config,
        MergeRemoteConfigKeys.energyDailyChallengeAmount,
      ),
      15,
    );
    expect(
      readMergeTunable(config, MergeRemoteConfigKeys.energyReviewDailyCap),
      30,
    );
  });

  test('a configured value wins over the default', () {
    final config = NoOpRemoteConfig()
      ..setDebugOverride(MergeRemoteConfigKeys.energyCap, ' 150 ');

    expect(readMergeTunable(config, MergeRemoteConfigKeys.energyCap), 150);
  });

  test('an invalid or negative value falls back to the default', () {
    final config = NoOpRemoteConfig()
      ..setDebugOverride(MergeRemoteConfigKeys.energyCap, 'many')
      ..setDebugOverride(MergeRemoteConfigKeys.energySpawnCost, '-3');

    expect(readMergeTunable(config, MergeRemoteConfigKeys.energyCap), 100);
    expect(readMergeTunable(config, MergeRemoteConfigKeys.energySpawnCost), 1);
  });
}
