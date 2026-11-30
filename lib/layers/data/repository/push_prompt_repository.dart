import 'package:injectable/injectable.dart';
import 'package:lume/core/storage/prefs_keys.dart';
import 'package:lume/core/storage/storage_client.dart';
import 'package:lume/layers/domain/repository/push_prompt_repository.dart';

@Injectable(as: IPushPromptRepository)
final class PushPromptRepository implements IPushPromptRepository {
  PushPromptRepository(this._storage);

  final IStorageClient _storage;

  @override
  Future<bool> hasSeenPushPrompt() async {
    final value = await _storage.read(PrefsKeys.pushPromptShown);
    return value == '1';
  }

  @override
  Future<void> markPushPromptSeen() {
    return _storage.write(PrefsKeys.pushPromptShown, '1');
  }
}
