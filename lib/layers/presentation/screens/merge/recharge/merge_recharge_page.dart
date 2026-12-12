import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lume/app/navigation/app_router.gr.dart';
import 'package:lume/core/di/di.dart';
import 'package:lume/layers/presentation/screens/merge/recharge/merge_recharge_activity.dart';
import 'package:lume/layers/presentation/screens/merge/recharge/merge_recharge_bloc.dart';
import 'package:lume/layers/presentation/screens/merge/recharge/merge_recharge_body.dart';
import 'package:lume/layers/presentation/screens/merge/recharge/merge_recharge_event.dart';
import 'package:lume/layers/presentation/screens/merge/recharge/merge_recharge_state.dart';

@RoutePage()
class MergeRechargePage extends StatelessWidget {
  const MergeRechargePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          getIt<MergeRechargeBloc>()..add(const MergeRechargeStarted()),
      child: const _MergeRechargeView(),
    );
  }
}

class _MergeRechargeView extends StatelessWidget {
  const _MergeRechargeView();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MergeRechargeBloc, MergeRechargeState>(
      listenWhen: (previous, current) =>
          previous.openDestination != current.openDestination &&
          current.openDestination != null,
      listener: (context, state) {
        final destination = state.openDestination;
        if (destination == null) return;
        context.read<MergeRechargeBloc>().add(
          const MergeRechargeDestinationHandled(),
        );
        context.router.navigate(
          DashboardRoute(
            children: [
              switch (destination) {
                MergeRechargeDestination.trail => const HomeRoute(),
                MergeRechargeDestination.game => const GamesHubRoute(),
              },
            ],
          ),
        );
      },
      builder: (context, state) {
        return MergeRechargeBody(
          state: state,
          onBack: () => context.router.maybePop(),
          onRetry: () => context.read<MergeRechargeBloc>().add(
            const MergeRechargeRetried(),
          ),
          onActivityPressed: (activity) => context
              .read<MergeRechargeBloc>()
              .add(MergeRechargeActivityPressed(activity)),
        );
      },
    );
  }
}
