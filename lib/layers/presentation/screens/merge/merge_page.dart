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
import 'package:lume/layers/presentation/screens/merge/widgets/merge_discovery_dialog.dart';

@RoutePage()
class MergePage extends StatelessWidget {
  const MergePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<MergeBloc>()..add(const MergeStarted()),
      child: MultiBlocListener(
        listeners: [
          BlocListener<MergeBloc, MergeState>(
            listenWhen: (previous, current) =>
                !previous.delivery.isDelivered && current.delivery.isDelivered,
            listener: (context, state) {
              final bloc = context.read<MergeBloc>();
              showMergeDeliveryDialog(
                context,
                state.delivery.reaction!,
              ).then((_) => bloc.add(const MergeDeliveryDismissed()));
            },
          ),
          BlocListener<MergeBloc, MergeState>(
            listenWhen: (previous, current) =>
                previous.currentDiscovery?.itemId !=
                    current.currentDiscovery?.itemId &&
                current.currentDiscovery != null,
            listener: (context, state) => _presentDiscovery(context, state),
          ),
        ],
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
              onAlbumPressed: () =>
                  context.router.push(const MergeAlbumRoute()),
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

  /// Shows the new discovery modal; "Want to know more?" opens the related
  /// trail or submodule. Any dismissal moves on to the next queued discovery.
  Future<void> _presentDiscovery(BuildContext context, MergeState state) async {
    final discovery = state.currentDiscovery;
    if (discovery == null) return;
    final bloc = context.read<MergeBloc>();
    final router = context.router;
    bloc.add(const MergeDiscoveryShown());
    final learnMore = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (ctx) => MergeDiscoveryDialog(
        discovery: discovery,
        onLearnMore: () => Navigator.of(ctx).pop(true),
        onClose: () => Navigator.of(ctx).pop(false),
      ),
    );
    final trailId = discovery.trailId;
    if (learnMore == true && trailId != null) {
      final submoduleId = discovery.submoduleId;
      // The next queued discovery waits until the player is back on the board.
      await router.push(
        submoduleId == null
            ? TrailDetailRoute(trailId: trailId)
            : SubmoduleSessionRoute(trailId: trailId, submoduleId: submoduleId),
      );
    }
    // The page may have been popped while the dialog or pushed route was
    // open; the queue dies with the bloc, so skipping is safe.
    if (!bloc.isClosed) bloc.add(const MergeDiscoveryDismissed());
  }
}
