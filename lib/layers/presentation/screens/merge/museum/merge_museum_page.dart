import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lume/core/di/di.dart';
import 'package:lume/layers/presentation/screens/merge/museum/merge_museum_bloc.dart';
import 'package:lume/layers/presentation/screens/merge/museum/merge_museum_body.dart';
import 'package:lume/layers/presentation/screens/merge/museum/merge_museum_event.dart';
import 'package:lume/layers/presentation/screens/merge/museum/merge_museum_state.dart';

@RoutePage()
class MergeMuseumPage extends StatelessWidget {
  const MergeMuseumPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<MergeMuseumBloc>()..add(const MergeMuseumStarted()),
      child: BlocBuilder<MergeMuseumBloc, MergeMuseumState>(
        builder: (context, state) {
          return MergeMuseumBody(
            state: state,
            onBack: () => context.router.maybePop(),
            onRetry: () =>
                context.read<MergeMuseumBloc>().add(const MergeMuseumRetried()),
            onUnlock: () => context.read<MergeMuseumBloc>().add(
              const MergeMuseumUnlockRequested(),
            ),
          );
        },
      ),
    );
  }
}
