import 'package:flutter_test/flutter_test.dart';
import 'package:lume/core/storage/cache_keys.dart';
import 'package:lume/core/storage/prefs_keys.dart';
import 'package:lume/core/storage/storage_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('deleteByPrefix removes only keys with the prefix', () async {
    SharedPreferences.setMockInitialValues({
      CacheKeys.profile: 'a',
      CacheKeys.submoduleGames(3): 'b',
      PrefsKeys.onboardingSeen: '1',
    });
    final storage = StorageClient(await SharedPreferences.getInstance());

    await storage.deleteByPrefix(CacheKeys.prefix);

    expect(await storage.containsKey(CacheKeys.profile), isFalse);
    expect(await storage.containsKey(CacheKeys.submoduleGames(3)), isFalse);
    expect(await storage.read(PrefsKeys.onboardingSeen), '1');
  });
}
