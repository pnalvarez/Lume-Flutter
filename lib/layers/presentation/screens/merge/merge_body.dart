import 'package:flutter/material.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_board_grid.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_delivery_notice.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_generator_dock.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_hud.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_order_strip.dart';
import 'package:lume_design_system/atoms/merge/merge_tokens.dart';
import 'package:lume_design_system/atoms/motion/motion.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:lume_design_system/atoms/typography/typography.dart' as typ;
import 'package:lume_design_system/molecules/buttons/lume_button.dart';
import 'package:lume_design_system/molecules/buttons/lume_icon_button.dart';
import 'package:lume_design_system/molecules/loaders/shimmer_box.dart';
import 'package:lume_design_system/organisms/navigation/page_header.dart';

/// The Merge board screen: HUD, open orders, the board and the generator dock.
/// No Bloc, router, or GetIt — safe for Widgetbook.
///
/// It draws [state] only. Spawning, merging, delivering and recharging are
/// callbacks the page wires up; while one is null its control stays off.
class MergeBody extends StatelessWidget {
  const MergeBody({
    super.key,
    required this.state,
    required this.onBack,
    this.onRetry,
    this.onRechargePressed,
    this.onAlbumPressed,
    this.onOrderPressed,
    this.onSpawn,
    this.onDeliveryDismissed,
    this.onCellTap,
    this.onDrop,
  });

  final MergeState state;
  final VoidCallback onBack;

  /// Tries the first load again (error and offline states).
  final VoidCallback? onRetry;

  /// Opens the recharge checklist.
  final VoidCallback? onRechargePressed;

  /// Opens the discoveries album. Null hides the entry.
  final VoidCallback? onAlbumPressed;

  /// Starts the delivery of the order with this id.
  final ValueChanged<String>? onOrderPressed;

  /// A generator was tapped.
  final ValueChanged<MergeGeneratorKind>? onSpawn;

  /// Closes the delivery notice (a refused or failed delivery).
  final VoidCallback? onDeliveryDismissed;

  /// A board cell was tapped.
  final ValueChanged<int>? onCellTap;

  /// A dragged item was dropped on a cell: `(from, to)`.
  final void Function(int from, int to)? onDrop;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final notice = state.delivery.notice;

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: PageHeader(
        title: mergeTitle,
        onBack: onBack,
        trailing: onAlbumPressed == null
            ? null
            : LumeIconButton(
                icon: Icons.collections_bookmark_rounded,
                tooltip: mergeAlbumEntry,
                onPressed: onAlbumPressed,
              ),
      ),
      body: SafeArea(
        child: Stack(
          children: [
            switch (state.status) {
              _ when state.isReady => _Ready(
                state: state,
                onRechargePressed: onRechargePressed,
                onOrderPressed: state.canDeliver ? onOrderPressed : null,
                onSpawn: onSpawn,
                onCellTap: onCellTap,
                onDrop: onDrop,
              ),
              MergeStatus.error => _Failure(
                title: mergeLoadError,
                onRetry: onRetry,
              ),
              MergeStatus.offline => _Failure(
                title: mergeOfflineTitle,
                message: mergeOfflineMessage,
                onRetry: onRetry,
              ),
              _ => const _Loading(),
            },
            if (notice != null)
              Positioned(
                left: AppSpacings.l,
                right: AppSpacings.l,
                bottom: AppSpacings.l,
                child: MergeDeliveryNotice(
                  message: notice,
                  problem: state.delivery.isProblem,
                  onDismiss: onDeliveryDismissed,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Ready extends StatelessWidget {
  const _Ready({
    required this.state,
    required this.onRechargePressed,
    required this.onOrderPressed,
    required this.onSpawn,
    required this.onCellTap,
    required this.onDrop,
  });

  final MergeState state;
  final VoidCallback? onRechargePressed;
  final ValueChanged<String>? onOrderPressed;
  final ValueChanged<MergeGeneratorKind>? onSpawn;
  final ValueChanged<int>? onCellTap;
  final void Function(int from, int to)? onDrop;

  @override
  Widget build(BuildContext context) {
    final orders = state.orderCards;

    return Padding(
      padding: const EdgeInsets.all(AppSpacings.l),
      child: Column(
        children: [
          MergeHud(
            energy: state.energy,
            coins: state.coins,
            energyCap: state.energyMax,
            onRechargePressed: onRechargePressed,
          ),
          if (orders.isNotEmpty) ...[
            const SizedBox(height: AppSpacings.m),
            MergeOrderStrip(orders: orders, onOrderPressed: onOrderPressed),
          ],
          const SizedBox(height: AppSpacings.m),
          Expanded(
            child: SingleChildScrollView(
              child: MergeBoardGrid(
                board: state.board,
                fullLabel: mergeBoardFull,
                semanticLabelOf: state.itemLabel,
                selectedIndex: state.selectedIndex,
                mergeReadyIndexes: state.mergeReadyIndexes,
                onCellTap: onCellTap,
                onDrop: onDrop,
              ),
            ),
          ),
          _FeedbackBanner(message: state.feedbackMessage),
          const SizedBox(height: AppSpacings.m),
          MergeGeneratorDock(
            slots: state.generatorSlots,
            energyEmpty: state.energyEmpty,
            boardFull: state.boardFull,
            onSpawn: onSpawn,
          ),
        ],
      ),
    );
  }
}

/// The message about the last tap on the board. It grows in and out.
class _FeedbackBanner extends StatelessWidget {
  const _FeedbackBanner({required this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = message;

    return AnimatedSize(
      duration: AppMotion.normal,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: AppMotion.normal,
        child: text == null
            ? const SizedBox(width: double.infinity)
            : Padding(
                key: ValueKey(text),
                padding: const EdgeInsets.only(top: AppSpacings.s),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    style: typ.labelM.copyWith(color: scheme.tertiary),
                  ),
                ),
              ),
      ),
    );
  }
}

/// Placeholders with the shape of the ready layout.
class _Loading extends StatelessWidget {
  const _Loading();

  static const double _hudHeight = 40;
  static const double _stripHeight = 96;
  static const double _dockHeight = 88;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacings.l),
      child: Column(
        children: [
          const ShimmerBox(height: _hudHeight),
          const SizedBox(height: AppSpacings.m),
          const ShimmerBox(height: _stripHeight),
          const SizedBox(height: AppSpacings.m),
          Expanded(
            child: ShimmerBox(
              height: double.infinity,
              borderRadius: BorderRadius.circular(AppMerge.cellRadius),
            ),
          ),
          const SizedBox(height: AppSpacings.m),
          const ShimmerBox(height: _dockHeight),
        ],
      ),
    );
  }
}

class _Failure extends StatelessWidget {
  const _Failure({required this.title, this.message, required this.onRetry});

  final String title;
  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacings.xl2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: typ.body3Light.copyWith(color: scheme.onSurface),
            ),
            if (message != null) ...[
              const SizedBox(height: AppSpacings.s),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: typ.body4Light.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: AppSpacings.l),
            LumeButton(
              label: mergeRetry,
              type: LumeButtonType.outlined,
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}
