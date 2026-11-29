import 'package:injectable/injectable.dart';
import 'package:lume/layers/domain/repository/push_prompt_repository.dart';

abstract interface class IHasSeenPushPrompt {
  Future<bool> call();
}

@Injectable(as: IHasSeenPushPrompt)
class HasSeenPushPrompt implements IHasSeenPushPrompt {
  HasSeenPushPrompt(this._repository);

  final IPushPromptRepository _repository;

  @override
  Future<bool> call() => _repository.hasSeenPushPrompt();
}
