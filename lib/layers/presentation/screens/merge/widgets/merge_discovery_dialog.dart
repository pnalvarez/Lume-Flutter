import 'package:flutter/material.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_item_art.dart';
import 'package:lume_design_system/atoms/spacing/radius.dart';
import 'package:lume_design_system/atoms/spacing/sizes.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:lume_design_system/atoms/typography/typography.dart' as typ;
import 'package:lume_design_system/molecules/buttons/lume_button.dart';

/// What the new discovery modal shows about one catalog item.
///
/// Built by the screen state from the catalog; the dialog only draws it.
class MergeDiscoveryUi {
  const MergeDiscoveryUi({
    required this.itemId,
    required this.chain,
    required this.level,
    required this.name,
    required this.creatorOrPeriod,
    required this.curiosity,
    this.detailImageUrl,
    this.trailId,
    this.submoduleId,
  });

  final String itemId;
  final String chain;
  final int level;
  final String name;
  final String creatorOrPeriod;
  final String curiosity;

  /// Address of the detail image; null when the item has none yet.
  final String? detailImageUrl;

  /// Trail the item links back to; null when it has no related trail.
  final int? trailId;

  /// Submodule of [trailId] the item links back to, when set.
  final int? submoduleId;

  /// Whether the "Want to know more?" button is offered.
  bool get canLearnMore => trailId != null;

  /// Whether a detail image can be loaded (otherwise the item art is shown).
  bool get hasDetailImage => detailImageUrl != null;
}

/// Modal shown the first time the player creates an item: a banner, the
/// detailed image, the item name, its creator or period and one curiosity.
///
/// No Bloc, router, or GetIt — safe for Widgetbook.
class MergeDiscoveryDialog extends StatelessWidget {
  const MergeDiscoveryDialog({
    super.key,
    required this.discovery,
    required this.onLearnMore,
    required this.onClose,
    this.artSource = const MergeEmojiArtSource(),
    this.showBanner = true,
    this.closeLabel = mergeDiscoveryClose,
  });

  final MergeDiscoveryUi discovery;

  /// Opens the trail or submodule the item links to. Only used when
  /// [MergeDiscoveryUi.canLearnMore] is true.
  final VoidCallback onLearnMore;
  final VoidCallback onClose;
  final MergeItemArtSource artSource;

  /// Whether the "new discovery" banner is drawn. Off when the item is shown
  /// again, for example in the album.
  final bool showBanner;

  /// Label of the close button.
  final String closeLabel;

  static const double _imageHeight = 180;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Dialog(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(AppSpacings.xl),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl2),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.dialogMaxWidth),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacings.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showBanner) ...[
                _Banner(scheme: scheme),
                const SizedBox(height: AppSpacings.l),
              ],
              _DetailImage(
                discovery: discovery,
                artSource: artSource,
                height: _imageHeight,
              ),
              const SizedBox(height: AppSpacings.l),
              Text(
                discovery.name,
                textAlign: TextAlign.center,
                style: typ.headlineXs.copyWith(color: scheme.onSurface),
              ),
              if (discovery.creatorOrPeriod.isNotEmpty) ...[
                const SizedBox(height: AppSpacings.xs),
                Text(
                  discovery.creatorOrPeriod,
                  textAlign: TextAlign.center,
                  style: typ.body4Medium.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (discovery.curiosity.isNotEmpty) ...[
                const SizedBox(height: AppSpacings.l),
                Text(
                  mergeDiscoveryCuriosityLabel,
                  style: typ.body5Semibold.copyWith(color: scheme.primary),
                ),
                const SizedBox(height: AppSpacings.xs),
                Text(
                  discovery.curiosity,
                  style: typ.body4Light.copyWith(color: scheme.onSurface),
                ),
              ],
              const SizedBox(height: AppSpacings.xl),
              if (discovery.canLearnMore) ...[
                LumeButton(
                  label: mergeDiscoveryLearnMore,
                  onPressed: onLearnMore,
                  isExpanded: true,
                ),
                const SizedBox(height: AppSpacings.s),
              ],
              LumeButton(
                label: closeLabel,
                type: discovery.canLearnMore
                    ? LumeButtonType.outlined
                    : LumeButtonType.elevated,
                onPressed: onClose,
                isExpanded: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.scheme});

  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.l),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacings.l,
          vertical: AppSpacings.s,
        ),
        child: Text(
          mergeDiscoveryBanner,
          textAlign: TextAlign.center,
          style: typ.body3Semibold.copyWith(color: scheme.onPrimaryContainer),
        ),
      ),
    );
  }
}

/// The detail image, or the item's board art when it has none or it fails.
class _DetailImage extends StatelessWidget {
  const _DetailImage({
    required this.discovery,
    required this.artSource,
    required this.height,
  });

  final MergeDiscoveryUi discovery;
  final MergeItemArtSource artSource;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final url = discovery.detailImageUrl;

    Widget art() => Center(
      child: artSource.build(
        context,
        chain: discovery.chain,
        level: discovery.level,
        size: height,
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.l),
      child: SizedBox(
        height: height,
        child: ColoredBox(
          color: scheme.surfaceContainerLow,
          child: url == null
              ? art()
              : Image.network(
                  url,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: height,
                  errorBuilder: (_, _, _) => art(),
                ),
        ),
      ),
    );
  }
}
