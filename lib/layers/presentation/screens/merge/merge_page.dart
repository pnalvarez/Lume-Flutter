import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lume/app/navigation/app_router.gr.dart';
import 'package:lume/core/di/di.dart';
import 'package:lume/layers/presentation/screens/merge/merge_bloc.dart';
import 'package:lume/layers/presentation/screens/merge/merge_body.dart';
import 'package:lume/layers/presentation/screens/merge/merge_event.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';

@RoutePage()
class MergePage extends StatelessWidget {
  const MergePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<MergeBloc>()..add(const MergeStarted()),
      child: BlocBuilder<MergeBloc, MergeState>(
        builder: (context, state) {
          return MergeBody(
            state: state,
            onBack: () => context.router.maybePop(),
            onRetry: () => context.read<MergeBloc>().add(const MergeRetried()),
            onSpawn: (generator) =>
                context.read<MergeBloc>().add(MergeSpawnRequested(generator)),
            onCellTap: (index) =>
                context.read<MergeBloc>().add(MergeCellTapped(index)),
            onDrop: (from, to) => context.read<MergeBloc>().add(
              MergeItemDropped(from: from, to: to),
            ),
            onRechargePressed: () =>
                context.router.push(const MergeRechargeRoute()),
          );
        },
      ),
    );
  }
}
