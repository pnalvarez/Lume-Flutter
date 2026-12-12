import 'package:flutter/material.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/recharge/merge_recharge_activity.dart';
import 'package:lume/layers/presentation/screens/merge/recharge/merge_recharge_state.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:lume_design_system/atoms/typography/typography.dart' as typ;
import 'package:lume_design_system/molecules/badges/amount_badge.dart';
import 'package:lume_design_system/molecules/bubbles/speech_bubble.dart';
import 'package:lume_design_system/molecules/buttons/lume_button.dart';
import 'package:lume_design_system/molecules/loaders/shimmer_box.dart';
import 'package:lume_design_system/molecules/progress/lume_progress_bar.dart';
import 'package:lume_design_system/molecules/tiles/checklist_row.dart';
import 'package:lume_design_system/organisms/navigation/page_header.dart';

/// The recharge checklist: Luminho's line, the energy progress and the
/// recommended activities with their energy reward.
/// No Bloc, router, or GetIt — safe for Widgetbook.
///
/// It draws [state] only. A row is ticked when the server's ledger says it
/// granted the energy; tapping a row opens the activity through
/// [onActivityPressed].
class MergeRechargeBody extends StatelessWidget {
  const MergeRechargeBody({
    super.key,
    required this.state,
    required this.onBack,
    this.onRetry,
    this.onActivityPressed,
  });

  final MergeRechargeState state;
  final VoidCallback onBack;

  /// Tries the first load again (error and offline states).
  final VoidCallback? onRetry;

  /// A row was tapped.
  final ValueChanged<MergeRechargeActivity>? onActivityPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: PageHeader(title: mergeRechargeTitle, onBack: onBack),
      body: SafeArea(
        child: switch (state.status) {
          _ when state.isReady => _Ready(
            state: state,
            onActivityPressed: onActivityPressed,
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
      ),
    );
  }
}

class _Ready extends StatelessWidget {
  const _Ready({required this.state, required this.onActivityPressed});

  final MergeRechargeState state;
  final ValueChanged<MergeRechargeActivity>? onActivityPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(AppSpacings.l),
      children: [
        SpeechBubble(
          avatar: const _LuminhoAvatar(),
          message: state.luminhoLine,
        ),
        const SizedBox(height: AppSpacings.l),
        LumeProgressBar(
          value: state.progress,
          label: state.progressLabel,
          showPercentage: false,
        ),
        const SizedBox(height: AppSpacings.l),
        Text(
          mergeRechargeActivitiesTitle,
          style: typ.body3Medium.copyWith(color: scheme.onSurface),
        ),
        const SizedBox(height: AppSpacings.s),
        for (final row in state.rows) ...[
          ChecklistRow(
            title: row.title,
            done: row.done,
            trailing: AmountBadge(
              text: row.rewardText,
              icon: Icons.bolt_rounded,
            ),
            onTap: onActivityPressed == null
                ? null
                : () => onActivityPressed!(row.activity),
          ),
          const SizedBox(height: AppSpacings.s),
        ],
      ],
    );
  }
}

/// Luminho's avatar: the first letter of the name on a tinted circle.
class _LuminhoAvatar extends StatelessWidget {
  const _LuminhoAvatar();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        shape: BoxShape.circle,
      ),
      child: Text(
        mergeRechargeLuminho.substring(0, 1),
        textScaler: TextScaler.noScaling,
        style: typ.labelM.copyWith(color: scheme.onSecondaryContainer),
      ),
    );
  }
}

/// Placeholders with the shape of the ready layout.
class _Loading extends StatelessWidget {
  const _Loading();

  static const double _bubbleHeight = 64;
  static const double _barHeight = 24;
  static const double _rowHeight = 48;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacings.l),
      child: Column(
        children: [
          const ShimmerBox(height: _bubbleHeight),
          const SizedBox(height: AppSpacings.l),
          const ShimmerBox(height: _barHeight),
          const SizedBox(height: AppSpacings.l),
          for (var i = 0; i < MergeRechargeActivity.values.length; i++) ...[
            const ShimmerBox(height: _rowHeight),
            const SizedBox(height: AppSpacings.s),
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
