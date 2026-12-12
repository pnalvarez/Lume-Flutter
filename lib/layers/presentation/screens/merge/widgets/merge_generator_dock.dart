import 'package:flutter/material.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume_design_system/atoms/merge/merge_tokens.dart';
import 'package:lume_design_system/atoms/motion/motion.dart';
import 'package:lume_design_system/atoms/spacing/sizes.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:lume_design_system/atoms/typography/typography.dart' as typ;

/// The generators the dock can show.
enum MergeGeneratorKind { easel, globe }

/// One generator in the dock.
///
/// [unlockHint] is what unlocks a locked generator. The caller owns the copy,
/// and it is ignored when [unlocked] is true.
class MergeGeneratorSlot {
  const MergeGeneratorSlot({
    required this.kind,
    required this.unlocked,
    this.unlockHint,
  });

  final MergeGeneratorKind kind;
  final bool unlocked;
  final String? unlockHint;
}

/// The dock at the bottom of the Merge board: one button per generator.
///
/// Bloc-free: it takes the slots, two flags and [onSpawn] only. Whether energy
/// is empty or the board is full is decided by the caller. While either flag is
/// set the unlocked generators are disabled and say why. A locked generator
/// never calls [onSpawn] and shows what unlocks it.
class MergeGeneratorDock extends StatelessWidget {
  const MergeGeneratorDock({
    super.key,
    required this.slots,
    this.energyEmpty = false,
    this.boardFull = false,
    this.onSpawn,
  });

  final List<MergeGeneratorSlot> slots;

  /// The player has no energy left.
  final bool energyEmpty;

  /// The board has no empty cell.
  final bool boardFull;

  final ValueChanged<MergeGeneratorKind>? onSpawn;

  /// Why spawning is off, or null when it is on. Board full wins over energy.
  String? get disabledReason {
    if (boardFull) return mergeGeneratorBoardFull;
    if (energyEmpty) return mergeGeneratorNoEnergy;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final reason = disabledReason;

    return Row(
      children: [
        for (var i = 0; i < slots.length; i++) ...[
          if (i > 0) const SizedBox(width: AppMerge.cellGap),
          Expanded(
            child: _GeneratorButton(
              slot: slots[i],
              disabledReason: reason,
              onTap: onSpawn == null ? null : () => onSpawn!(slots[i].kind),
            ),
          ),
        ],
      ],
    );
  }
}

class _GeneratorButton extends StatelessWidget {
  const _GeneratorButton({
    required this.slot,
    required this.disabledReason,
    required this.onTap,
  });

  final MergeGeneratorSlot slot;
  final String? disabledReason;
  final VoidCallback? onTap;

  static const double _emojiSize = AppSizes.iconL;
  static const double _disabledOpacity = 0.5;

  String get _name => switch (slot.kind) {
    MergeGeneratorKind.easel => mergeGeneratorEasel,
    MergeGeneratorKind.globe => mergeGeneratorGlobe,
  };

  String get _emoji => switch (slot.kind) {
    MergeGeneratorKind.easel => '🎨',
    MergeGeneratorKind.globe => '🌍',
  };

  MergeChainAccent get _accent => switch (slot.kind) {
    MergeGeneratorKind.easel => AppMerge.Chain.art,
    MergeGeneratorKind.globe => AppMerge.Chain.geography,
  };

  Widget _glyph(ColorScheme scheme) {
    if (!slot.unlocked) {
      return Icon(
        Icons.lock_rounded,
        size: _emojiSize,
        color: scheme.onSurfaceVariant,
      );
    }
    return Text(
      _emoji,
      textScaler: TextScaler.noScaling,
      style: const TextStyle(fontSize: _emojiSize, height: 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final unlocked = slot.unlocked;
    final enabled = unlocked && disabledReason == null && onTap != null;
    final caption = unlocked ? disabledReason : slot.unlockHint;

    return Semantics(
      label: _name,
      hint: caption,
      button: true,
      enabled: enabled,
      child: ExcludeSemantics(
        child: AnimatedOpacity(
          opacity: enabled ? 1 : _disabledOpacity,
          duration: AppMotion.fast,
          child: Material(
            color: unlocked ? _accent.container : scheme.surfaceContainerHigh,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppMerge.cellRadius),
              side: BorderSide(
                color: unlocked ? _accent.accent : scheme.outlineVariant,
                width: AppMerge.borderThin,
              ),
            ),
            child: InkWell(
              onTap: enabled ? onTap : null,
              borderRadius: BorderRadius.circular(AppMerge.cellRadius),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppSizes.touchComfort,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacings.s),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _glyph(scheme),
                      const SizedBox(height: AppSpacings.xs),
                      Text(
                        _name,
                        style: typ.labelM.copyWith(color: scheme.onSurface),
                      ),
                      if (caption != null)
                        Text(
                          caption,
                          textAlign: TextAlign.center,
                          style: typ.labelS.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
