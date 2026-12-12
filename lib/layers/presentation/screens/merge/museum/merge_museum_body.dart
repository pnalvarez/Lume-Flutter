import 'package:flutter/material.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/museum/merge_museum_state.dart';
import 'package:lume_design_system/atoms/spacing/radius.dart';
import 'package:lume_design_system/atoms/spacing/sizes.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:lume_design_system/atoms/typography/typography.dart' as typ;
import 'package:lume_design_system/molecules/buttons/lume_button.dart';
import 'package:lume_design_system/molecules/loaders/shimmer_box.dart';
import 'package:lume_design_system/molecules/progress/lume_progress_bar.dart';
import 'package:lume_design_system/organisms/navigation/page_header.dart';

/// The Merge museum screen: the museum level, its stages, what each one
/// unlocks and the action that buys the next stage. No Bloc, router, or
/// GetIt — safe for Widgetbook.
///
/// It draws [state] only. While [onUnlock] is null the action stays off.
class MergeMuseumBody extends StatelessWidget {
  const MergeMuseumBody({
    super.key,
    required this.state,
    required this.onBack,
    this.onRetry,
    this.onUnlock,
  });

  final MergeMuseumState state;
  final VoidCallback onBack;

  /// Tries the first load again (error and offline states).
  final VoidCallback? onRetry;

  /// Buys the next stage.
  final VoidCallback? onUnlock;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: PageHeader(title: mergeMuseumTitle, onBack: onBack),
      body: SafeArea(
        child: switch (state.status) {
          _ when state.isReady => _Ready(state: state, onUnlock: onUnlock),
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
      ),
    );
  }
}

class _Ready extends StatelessWidget {
  const _Ready({required this.state, required this.onUnlock});

  final MergeMuseumState state;
  final VoidCallback? onUnlock;

  @override
  Widget build(BuildContext context) {
    final stages = state.stages;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacings.l),
            children: [
              _Level(state: state),
              for (final stage in stages) ...[
                const SizedBox(height: AppSpacings.m),
                _StageCard(stage: stage),
              ],
            ],
          ),
        ),
        _UnlockBar(state: state, onUnlock: onUnlock),
      ],
    );
  }
}

class _Level extends StatelessWidget {
  const _Level({required this.state});

  final MergeMuseumState state;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          mergeMuseumLevelLabel,
          style: typ.labelM.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacings.xs),
        Text(
          mergeMuseumLevelOf(state.currentStage, state.stageCount),
          style: typ.headingH4.copyWith(color: scheme.onSurface),
        ),
        const SizedBox(height: AppSpacings.s),
        LumeProgressBar(value: state.progress, showPercentage: false),
      ],
    );
  }
}

class _StageCard extends StatelessWidget {
  const _StageCard({required this.stage});

  final MergeMuseumStageUi stage;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final statusLabel = stage.isReached
        ? mergeMuseumStageReached
        : stage.isNext
        ? mergeMuseumStageNext
        : mergeMuseumStageLocked;

    return Container(
      padding: const EdgeInsets.all(AppSpacings.l),
      decoration: BoxDecoration(
        color: stage.isNext
            ? scheme.primaryContainer
            : scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.m),
        border: Border.all(
          color: stage.isNext ? scheme.primary : scheme.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                stage.isReached
                    ? Icons.check_circle_rounded
                    : Icons.lock_outline_rounded,
                size: AppSizes.iconM,
                color: stage.isReached
                    ? scheme.primary
                    : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacings.s),
              Expanded(
                child: Text(
                  stage.name,
                  style: typ.body3Semibold.copyWith(color: scheme.onSurface),
                ),
              ),
              Text(
                statusLabel,
                style: typ.tagS.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
          if (!stage.isReached) ...[
            const SizedBox(height: AppSpacings.s),
            Row(
              children: [
                Icon(
                  Icons.monetization_on_rounded,
                  size: AppSizes.iconXs,
                  color: scheme.tertiary,
                ),
                const SizedBox(width: AppSpacings.xs),
                Text(
                  '${stage.coinCost}',
                  style: typ.labelM.copyWith(color: scheme.onSurface),
                ),
              ],
            ),
          ],
          if (stage.unlockLabels.isNotEmpty) ...[
            const SizedBox(height: AppSpacings.s),
            Text(
              mergeMuseumUnlocksTitle,
              style: typ.labelS.copyWith(color: scheme.onSurfaceVariant),
            ),
            for (final label in stage.unlockLabels)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacings.xs),
                child: Text(
                  label,
                  style: typ.body4Light.copyWith(color: scheme.onSurface),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// The unlock action, fixed under the list.
class _UnlockBar extends StatelessWidget {
  const _UnlockBar({required this.state, required this.onUnlock});

  final MergeMuseumState state;
  final VoidCallback? onUnlock;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final next = state.nextStage;

    return Container(
      padding: const EdgeInsets.all(AppSpacings.l),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.unlockFailed)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacings.s),
              child: Text(
                mergeMuseumUnlockError,
                textAlign: TextAlign.center,
                style: typ.body4Light.copyWith(color: scheme.error),
              ),
            ),
          if (next == null)
            Text(
              mergeMuseumComplete,
              textAlign: TextAlign.center,
              style: typ.body3Semibold.copyWith(color: scheme.onSurface),
            )
          else ...[
            if (state.missingCoins > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacings.s),
                child: Text(
                  mergeMuseumMissingCoins(state.missingCoins),
                  textAlign: TextAlign.center,
                  style: typ.body4Light.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            LumeButton(
              label: mergeMuseumUnlockAction,
              isExpanded: true,
              isEnabled: state.canUnlock,
              isLoading: state.unlocking,
              onPressed: onUnlock,
            ),
          ],
        ],
      ),
    );
  }
}

/// Placeholders with the shape of the ready layout.
class _Loading extends StatelessWidget {
  const _Loading();

  static const double _levelHeight = 72;
  static const double _stageHeight = 96;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacings.l),
      child: Column(
        children: [
          const ShimmerBox(height: _levelHeight),
          for (var i = 0; i < MergeMuseumState.maxVisibleStages; i++) ...[
            const SizedBox(height: AppSpacings.m),
            const ShimmerBox(height: _stageHeight),
          ],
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
