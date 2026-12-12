import 'package:flutter/foundation.dart';

enum MergeStatus { loading, ready }

@immutable
final class MergeState {
  const MergeState({this.status = MergeStatus.loading});

  final MergeStatus status;

  bool get isLoading => status == MergeStatus.loading;

  MergeState copyWith({MergeStatus? status}) {
    return MergeState(status: status ?? this.status);
  }

  @override
  bool operator ==(Object other) =>
      other is MergeState && other.status == status;

  @override
  int get hashCode => status.hashCode;
}
