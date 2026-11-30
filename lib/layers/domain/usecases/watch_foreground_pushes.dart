import 'package:injectable/injectable.dart';
import 'package:lume/layers/domain/repository/push_device_repository.dart';

/// Pushes received while the app is in the foreground; each value is the
/// push `attempt` (1 to 3) or `null` when unknown.
abstract interface class IWatchForegroundPushes {
  Stream<int?> call();
}

@Injectable(as: IWatchForegroundPushes)
class WatchForegroundPushes implements IWatchForegroundPushes {
  WatchForegroundPushes(this._repository);

  final IPushDeviceRepository _repository;

  @override
  Stream<int?> call() => _repository.watchForegroundPushes();
}
