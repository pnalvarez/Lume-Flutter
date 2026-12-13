import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lume/app/navigation/app_router.gr.dart';
import 'package:lume/core/di/di.dart';
import 'package:lume/layers/presentation/screens/merge/merge_bloc.dart';
import 'package:lume/layers/presentation/screens/merge/merge_body.dart';
import 'package:lume/layers/presentation/screens/merge/merge_event.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_discovery_dialog.dart';

@RoutePage()
class MergePage extends StatelessWidget {
  const MergePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<MergeBloc>()..add(const MergeStarted()),
      child: BlocListener<MergeBloc, MergeState>(
        listenWhen: (previous, current) =>
            previous.currentDiscovery?.itemId !=
                current.currentDiscovery?.itemId &&
            current.currentDiscovery != null,
        listener: (context, state) => _presentDiscovery(context, state),
        child: BlocBuilder<MergeBloc, MergeState>(
          builder: (context, state) {
            return MergeBody(
              state: state,
              onBack: () => context.router.maybePop(),
              onRetry: () =>
                  context.read<MergeBloc>().add(const MergeRetried()),
              onSpawn: (generator) =>
                  context.read<MergeBloc>().add(MergeSpawnRequested(generator)),
              onCellTap: (index) =>
                  context.read<MergeBloc>().add(MergeCellTapped(index)),
              onDrop: (from, to) => context.read<MergeBloc>().add(
                MergeItemDropped(from: from, to: to),
              ),
              onRechargePressed: () =>
                  context.router.push(const MergeRechargeRoute()),
              onAlbumPressed: () =>
                  context.router.push(const MergeAlbumRoute()),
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
