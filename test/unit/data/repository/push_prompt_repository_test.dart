import 'package:flutter_test/flutter_test.dart';
import 'package:lume/core/storage/in_memory_storage_client.dart';
import 'package:lume/core/storage/prefs_keys.dart';
import 'package:lume/layers/data/repository/push_prompt_repository.dart';

void main() {
  test('hasSeenPushPrompt is false until marked, then stays true', () async {
    final storage = InMemoryStorageClient();
    final sut = PushPromptRepository(storage);

    expect(await sut.hasSeenPushPrompt(), isFalse);
    await sut.markPushPromptSeen();
    expect(await sut.hasSeenPushPrompt(), isTrue);
    expect(await storage.read(PrefsKeys.pushPromptShown), '1');

    // A new repository over the same storage (next app launch) still knows.
    expect(await PushPromptRepository(storage).hasSeenPushPrompt(), isTrue);
  });
}
