import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lume/app/navigation/app_router.gr.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/core/di/di.dart';
import 'package:lume/layers/presentation/screens/merge/album/merge_album_bloc.dart';
import 'package:lume/layers/presentation/screens/merge/album/merge_album_body.dart';
import 'package:lume/layers/presentation/screens/merge/album/merge_album_event.dart';
import 'package:lume/layers/presentation/screens/merge/album/merge_album_state.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_discovery_dialog.dart';

@RoutePage()
class MergeAlbumPage extends StatelessWidget {
  const MergeAlbumPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<MergeAlbumBloc>()..add(const MergeAlbumStarted()),
      child: BlocListener<MergeAlbumBloc, MergeAlbumState>(
        listenWhen: (previous, current) =>
            previous.openedItem?.itemId != current.openedItem?.itemId &&
            current.openedItem != null,
        listener: (context, state) => _presentItem(context, state),
        child: BlocBuilder<MergeAlbumBloc, MergeAlbumState>(
          builder: (context, state) {
            final bloc = context.read<MergeAlbumBloc>();
            return MergeAlbumBody(
              state: state,
              onBack: () => context.router.maybePop(),
              onRetry: () => bloc.add(const MergeAlbumRetried()),
              onItemTap: (itemId) => bloc.add(MergeAlbumItemOpened(itemId)),
            );
          },
        ),
      ),
    );
  }

  /// Shows the item view; "Want to know more?" opens the related trail or
  /// submodule. Any dismissal closes the view in the bloc.
  Future<void> _presentItem(
    BuildContext context,
    MergeAlbumState state,
  ) async {
    final item = state.openedItem;
    if (item == null) return;
    final bloc = context.read<MergeAlbumBloc>();
    final router = context.router;
    final learnMore = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (ctx) => MergeDiscoveryDialog(
        discovery: item,
        showBanner: false,
        closeLabel: mergeAlbumItemClose,
        onLearnMore: () => Navigator.of(ctx).pop(true),
        onClose: () => Navigator.of(ctx).pop(false),
      ),
    );
    final trailId = item.trailId;
    if (learnMore == true && trailId != null) {
      final submoduleId = item.submoduleId;
      await router.push(
        submoduleId == null
            ? TrailDetailRoute(trailId: trailId)
            : SubmoduleSessionRoute(trailId: trailId, submoduleId: submoduleId),
      );
    }
    // The page may have been popped while the dialog or pushed route was
    // open; the bloc is closed with it, so skipping is safe.
    if (!bloc.isClosed) bloc.add(const MergeAlbumItemClosed());
  }
}
