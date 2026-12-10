import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/layers/presentation/screens/merge/merge_bloc.dart';
import 'package:lume/layers/presentation/screens/merge/merge_event.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';

void main() {
  test('starts loading', () {
    expect(MergeBloc().state.isLoading, isTrue);
  });

  blocTest<MergeBloc, MergeState>(
    'started moves to ready',
    build: MergeBloc.new,
    act: (bloc) => bloc.add(const MergeStarted()),
    expect: () => [const MergeState(status: MergeStatus.ready)],
  );
}
