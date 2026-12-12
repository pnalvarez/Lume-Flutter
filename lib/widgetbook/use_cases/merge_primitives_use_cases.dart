import 'package:flutter/material.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/presentation/shared/lume_logo.dart';
import 'package:lume_design_system/atoms/colors/colors.dart';
import 'package:lume_design_system/atoms/spacing/sizes.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:lume_design_system/molecules/badges/reward_badge.dart';
import 'package:lume_design_system/molecules/bubbles/speech_bubble.dart';
import 'package:lume_design_system/molecules/chips/stat_chip.dart';
import 'package:lume_design_system/molecules/progress/lume_progress_bar.dart';
import 'package:lume_design_system/molecules/tiles/checklist_row.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

const _gap = SizedBox(height: AppSpacings.m);

Widget _page(List<Widget> children) {
  return Scaffold(
    body: Padding(
      padding: const EdgeInsets.all(AppSpacings.xl2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    ),
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Merge]/Stat chip',
  name: 'Energy and coins',
  type: StatChip,
)
Widget mergeStatChips(BuildContext context) {
  return _page([
    const StatChip(
      icon: Icons.bolt_rounded,
      label: mergeEnergyLabel,
      value: '7',
      cap: '10',
    ),
    _gap,
    const StatChip(
      icon: Icons.bolt_rounded,
      label: mergeEnergyLabel,
      value: '0',
      cap: '10',
    ),
    _gap,
    StatChip(
      icon: Icons.monetization_on_rounded,
      label: mergeCoinsLabel,
      value: '1 250',
      iconColor: AppColors.Extra.amber,
    ),
  ]);
}

@widgetbook.UseCase(
  path: '[Lume]/[Merge]/Progress bar',
  name: 'Energy fill',
  type: LumeProgressBar,
)
Widget mergeProgressBar(BuildContext context) {
  final value = context.knobs.double.slider(
    label: 'Value',
    initialValue: 0.6,
    min: 0,
    max: 1,
  );
  return _page([LumeProgressBar(value: value)]);
}

@widgetbook.UseCase(
  path: '[Lume]/[Merge]/Reward badge',
  name: 'Energy and coins',
  type: RewardBadge,
)
Widget mergeRewardBadges(BuildContext context) {
  return _page([
    const RewardBadge(kind: RewardKind.energy, amount: '+5'),
    _gap,
    const RewardBadge(kind: RewardKind.coins, amount: '+25'),
  ]);
}

@widgetbook.UseCase(
  path: '[Lume]/[Merge]/Speech bubble',
  name: 'Luminho',
  type: SpeechBubble,
)
Widget mergeSpeechBubble(BuildContext context) {
  final message = context.knobs.string(
    label: 'Message',
    initialValue: mergeLuminhoMessage,
  );
  return _page([
    SpeechBubble(
      avatar: const LumeLogo(
        size: AppSizes.avatarM,
        variant: LumeLogoVariant.surface,
      ),
      message: message,
    ),
  ]);
}

@widgetbook.UseCase(
  path: '[Lume]/[Merge]/Checklist row',
  name: 'States',
  type: ChecklistRow,
)
Widget mergeChecklistRows(BuildContext context) {
  return _page([
    ChecklistRow(
      title: mergeChecklistReadCard,
      done: false,
      trailing: const RewardBadge(kind: RewardKind.energy, amount: '+2'),
      onTap: () {},
    ),
    _gap,
    ChecklistRow(
      title: mergeChecklistPlayMatch,
      done: true,
      trailing: const RewardBadge(kind: RewardKind.coins, amount: '+25'),
      onTap: () {},
    ),
    _gap,
    const ChecklistRow(title: mergeChecklistDailyChallenge, done: false),
  ]);
}
