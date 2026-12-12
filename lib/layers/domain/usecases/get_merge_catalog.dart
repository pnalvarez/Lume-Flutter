import 'package:injectable/injectable.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/repository/merge_repository.dart';

abstract interface class IGetMergeCatalog {
  /// The Merge catalog: items, orders and museum stages. Served from the
  /// cached copy when the backend cannot be reached.
  Future<MergeCatalog> call();
}

@Injectable(as: IGetMergeCatalog)
class GetMergeCatalog implements IGetMergeCatalog {
  GetMergeCatalog(this._repository);

  final IMergeRepository _repository;

  @override
  Future<MergeCatalog> call() => _repository.getCatalog();
}
