import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lume/app/navigation/app_router.gr.dart';
import 'package:lume/core/di/di.dart';
import 'package:lume/layers/presentation/screens/merge/merge_bloc.dart';
import 'package:lume/layers/presentation/screens/merge/merge_body.dart';
import 'package:lume/layers/presentation/screens/merge/merge_event.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_delivery_dialog.dart';

@RoutePage()
class MergePage extends StatelessWidget {
  const MergePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<MergeBloc>()..add(const MergeStarted()),
      child: BlocListener<MergeBloc, MergeState>(
        listenWhen: (previous, current) =>
            !previous.delivery.isDelivered && current.delivery.isDelivered,
        listener: (context, state) {
          final bloc = context.read<MergeBloc>();
          showMergeDeliveryDialog(
            context,
            state.delivery.reaction!,
          ).then((_) => bloc.add(const MergeDeliveryDismissed()));
        },
        child: BlocBuilder<MergeBloc, MergeState>(
          builder: (context, state) {
            final bloc = context.read<MergeBloc>();
            return MergeBody(
              state: state,
              onBack: () => context.router.maybePop(),
              onRetry: () => bloc.add(const MergeRetried()),
              onSpawn: (generator) => bloc.add(MergeSpawnRequested(generator)),
              onCellTap: (index) => bloc.add(MergeCellTapped(index)),
              onDrop: (from, to) =>
                  bloc.add(MergeItemDropped(from: from, to: to)),
              onRechargePressed: () =>
                  context.router.push(const MergeRechargeRoute()),
              onOrderPressed: (orderId) =>
                  bloc.add(MergeOrderDeliveryRequested(orderId)),
              onDeliveryDismissed: () =>
                  bloc.add(const MergeDeliveryDismissed()),
            );
          },
        ),
      ),
    );
  }
}
