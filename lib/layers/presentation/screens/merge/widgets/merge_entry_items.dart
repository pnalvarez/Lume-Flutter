import 'package:flutter/material.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume_design_system/atoms/spacing/radius.dart';
import 'package:lume_design_system/organisms/list_item/list_item.dart';
import 'package:lume_design_system/organisms/list_item/list_item_trait.dart';

/// The hero card on Home that opens Lume Merge.
///
/// Bloc-free: it takes [onPressed] only. Whether it shows at all (the
/// `lume_merge_enabled` flag) is decided by the caller, so the card itself
/// has no flag logic.
class MergeHomeCard extends StatelessWidget {
  const MergeHomeCard({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return ListItem(
      trait: ListItemTrait.brand,
      borderRadius: AppRadius.xl,
      showShadow: true,
      isExpanded: true,
      onTap: onPressed,
      input: IconTitleDescriptionInput(
        leadingIcon: Icons.museum_rounded,
        title: mergeHomeCardTitle,
        description: mergeHomeCardDescription,
        descriptionMaxLines: null,
      ),
    );
  }
}

/// The tile in the Games Hub that opens Lume Merge.
///
/// Bloc-free: it takes [onPressed] only. The flag check is the caller's.
class MergeHubTile extends StatelessWidget {
  const MergeHubTile({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return ListItem(
      trait: ListItemTrait.secondary,
      borderRadius: AppRadius.xl,
      showShadow: true,
      isExpanded: true,
      onTap: onPressed,
      input: IconTitleDescriptionInput(
        leadingIcon: Icons.extension_rounded,
        title: mergeHubTileTitle,
        description: mergeHubTileDescription,
        descriptionMaxLines: null,
      ),
    );
  }
}
