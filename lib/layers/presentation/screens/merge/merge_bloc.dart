import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:lume/layers/presentation/screens/merge/merge_event.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';

@injectable
final class MergeBloc extends Bloc<MergeEvent, MergeState> {
  MergeBloc() : super(const MergeState()) {
    on<MergeStarted>(_onStarted);
  }

  void _onStarted(MergeStarted event, Emitter<MergeState> emit) {
    emit(state.copyWith(status: MergeStatus.ready));
  }
}
