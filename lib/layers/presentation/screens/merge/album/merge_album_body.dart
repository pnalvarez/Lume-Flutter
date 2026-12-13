import 'package:flutter/material.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/presentation/screens/merge/album/merge_album_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_item_art.dart';
import 'package:lume_design_system/atoms/spacing/radius.dart';
import 'package:lume_design_system/atoms/spacing/sizes.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:lume_design_system/atoms/typography/typography.dart' as typ;
import 'package:lume_design_system/molecules/buttons/lume_button.dart';
import 'package:lume_design_system/molecules/loaders/shimmer_box.dart';
import 'package:lume_design_system/molecules/progress/lume_progress_bar.dart';
import 'package:lume_design_system/organisms/navigation/page_header.dart';

/// The discoveries album: themed collections with their progress and one slot
/// per item, found or not found yet. No Bloc, router, or GetIt — safe for
/// Widgetbook.
///
/// It draws [state] only. While [onItemTap] is null the slots stay off.
class MergeAlbumBody extends StatelessWidget {
  const MergeAlbumBody({
    super.key,
    required this.state,
    required this.onBack,
    this.onRetry,
    this.onItemTap,
    this.artSource = const MergeEmojiArtSource(),
  });

  final MergeAlbumState state;
  final VoidCallback onBack;

  /// Tries the first load again (error and offline states).
  final VoidCallback? onRetry;

  /// A found item was tapped; receives the catalog item id.
  final ValueChanged<String>? onItemTap;
  final MergeItemArtSource artSource;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: PageHeader(title: mergeAlbumTitle, onBack: onBack),
      body: SafeArea(
        child: switch (state.status) {
          _ when state.isReady => _Ready(
            state: state,
            onItemTap: onItemTap,
            artSource: artSource,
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
  const _Ready({
    required this.state,
    required this.onItemTap,
    required this.artSource,
  });

  final MergeAlbumState state;
  final ValueChanged<String>? onItemTap;
  final MergeItemArtSource artSource;

  @override
  Widget build(BuildContext context) {
    if (state.isEmpty) {
      return const _Message(text: mergeAlbumEmpty);
    }

    return ListView(
      padding: const EdgeInsets.all(AppSpacings.l),
      children: [
        _Summary(state: state),
        for (final collection in state.collections) ...[
          const SizedBox(height: AppSpacings.m),
          _CollectionCard(
            collection: collection,
            onItemTap: onItemTap,
            artSource: artSource,
          ),
        ],
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.state});

  final MergeAlbumState state;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          mergeAlbumSummaryLabel,
          style: typ.labelM.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacings.xs),
        Text(
          state.progressLabel,
          style: typ.headingH4.copyWith(color: scheme.onSurface),
        ),
        const SizedBox(height: AppSpacings.s),
        LumeProgressBar(value: state.progress, showPercentage: false),
      ],
    );
  }
}

class _CollectionCard extends StatelessWidget {
  const _CollectionCard({
    required this.collection,
    required this.onItemTap,
    required this.artSource,
  });

  final MergeAlbumCollectionUi collection;
  final ValueChanged<String>? onItemTap;
  final MergeItemArtSource artSource;

  static const int _columns = 4;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacings.l),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.m),
        border: Border.all(
          color: collection.isComplete
              ? scheme.primary
              : scheme.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  collection.title,
                  style: typ.body3Semibold.copyWith(color: scheme.onSurface),
                ),
              ),
              Text(
                collection.progressLabel,
                style: typ.labelM.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: AppSpacings.s),
          LumeProgressBar(value: collection.progress, showPercentage: false),
          const SizedBox(height: AppSpacings.m),
          GridView.count(
            crossAxisCount: _columns,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: AppSpacings.s,
            crossAxisSpacing: AppSpacings.s,
            children: [
              for (final slot in collection.slots)
                _Slot(
                  slot: slot,
                  artSource: artSource,
                  onTap: slot.isFound && onItemTap != null
                      ? () => onItemTap!(slot.itemId)
                      : null,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One item of a collection: its art when found, a lock when not found yet.
class _Slot extends StatelessWidget {
  const _Slot({
    required this.slot,
    required this.artSource,
    required this.onTap,
  });

  final MergeAlbumSlotUi slot;
  final MergeItemArtSource artSource;
  final VoidCallback? onTap;

  static const double _artSize = 48;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Semantics(
      button: slot.isFound,
      label: slot.isFound ? slot.name : mergeAlbumNotFound,
      excludeSemantics: true,
      child: Material(
        color: slot.isFound
            ? scheme.primaryContainer
            : scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.m),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.m),
          onTap: onTap,
          child: Center(
            child: slot.isFound
                ? FittedBox(
                    child: artSource.build(
                      context,
                      chain: slot.chain,
                      level: slot.level,
                      size: _artSize,
                    ),
                  )
                : Icon(
                    Icons.lock_outline_rounded,
                    size: AppSizes.iconM,
                    color: scheme.onSurfaceVariant,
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

  static const double _summaryHeight = 72;
  static const double _collectionHeight = 220;
  static const int _collections = 4;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacings.l),
      child: Column(
        children: [
          const ShimmerBox(height: _summaryHeight),
          for (var i = 0; i < _collections; i++) ...[
            const SizedBox(height: AppSpacings.m),
            const ShimmerBox(height: _collectionHeight),
          ],
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacings.xl2),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: typ.body3Light.copyWith(color: scheme.onSurface),
        ),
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
