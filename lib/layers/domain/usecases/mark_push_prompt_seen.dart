import 'package:injectable/injectable.dart';
import 'package:lume/layers/domain/repository/push_prompt_repository.dart';

abstract interface class IMarkPushPromptSeen {
  Future<void> call();
}

@Injectable(as: IMarkPushPromptSeen)
class MarkPushPromptSeen implements IMarkPushPromptSeen {
  MarkPushPromptSeen(this._repository);

  final IPushPromptRepository _repository;

  @override
  Future<void> call() => _repository.markPushPromptSeen();
}
