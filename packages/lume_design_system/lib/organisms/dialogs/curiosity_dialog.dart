import 'package:flutter/material.dart';
import 'package:lume_design_system/atoms/spacing/radius.dart';
import 'package:lume_design_system/atoms/spacing/sizes.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:lume_design_system/atoms/typography/typography.dart' as typ;
import 'package:lume_design_system/molecules/buttons/lume_button.dart';
import 'package:lume_design_system/molecules/loaders/circular_loader.dart';

/// Fraction of the screen height the dialog occupies.
const double _heightFactor = 0.7;

/// Modal card with a full-bleed background image, a dark scrim, a title, a
/// paragraph and a close button.
///
/// Copy-agnostic: all strings come from the caller. While the remote image
/// loads, an opaque surface with a spinner is shown and the text is hidden
/// (the close button is hidden too; the barrier/back still dismiss). When [imageUrl] is null/empty or fails
/// to load, a brand gradient is used and the text is shown immediately.
class CuriosityDialog extends StatefulWidget {
  const CuriosityDialog({
    super.key,
    required this.title,
    required this.paragraph,
    required this.closeLabel,
    required this.onClose,
    this.imageUrl,
    this.eyebrow,
  });

  final String title;
  final String paragraph;
  final String closeLabel;
  final VoidCallback onClose;
  final String? imageUrl;

  /// Small label above the title (e.g. "Curiosity of the day").
  final String? eyebrow;

  @override
  State<CuriosityDialog> createState() => _CuriosityDialogState();
}

class _CuriosityDialogState extends State<CuriosityDialog> {
  bool _imageLoaded = false;
  bool _imageFailed = false;

  @override
  void didUpdateWidget(CuriosityDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _imageLoaded = false;
      _imageFailed = false;
    }
  }

  void _markLoaded() {
    if (_imageLoaded) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _imageLoaded = true);
    });
  }

  void _markFailed() {
    if (_imageFailed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _imageFailed = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.title;
    final paragraph = widget.paragraph;
    final eyebrow = widget.eyebrow;
    final cs = Theme.of(context).colorScheme;
    final url = widget.imageUrl;
    final hasImage = url != null && url.isNotEmpty && !_imageFailed;
    final isLoading = hasImage && !_imageLoaded;
    final onScrim = cs.onPrimary;
    final height = MediaQuery.sizeOf(context).height * _heightFactor;

    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(AppSpacings.xl),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: AppSizes.dialogMaxWidth,
          minHeight: height,
          maxHeight: height,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.xl3),
          child: Stack(
            // Force every child (image, scrim, content) to the card's full
            // size instead of letting the Stack shrink to its content.
            fit: StackFit.expand,
            children: [
              // Always painted so no transparent band shows through the
              // transparent Dialog while the image loads or has transparency.
              _GradientBackground(cs: cs),
              if (hasImage)
                Image.network(
                  url,
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                  width: double.infinity,
                  height: double.infinity,
                  frameBuilder: (_, child, frame, sync) {
                    if (frame != null || sync) _markLoaded();
                    return child;
                  },
                  errorBuilder: (_, _, _) {
                    _markFailed();
                    return const SizedBox.shrink();
                  },
                ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.35),
                        Colors.black.withValues(alpha: 0.8),
                      ],
                    ),
                  ),
                ),
              ),
              if (isLoading)
                Positioned.fill(
                  child: ColoredBox(
                    color: cs.surface,
                    child: const Center(child: CircularLoader()),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(AppSpacings.xl2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (isLoading)
                      const Spacer()
                    else ...[
                      const SizedBox(height: AppSpacings.xl3),
                      if (eyebrow != null) ...[
                        Text(
                          eyebrow,
                          style: typ.body4Semibold.copyWith(
                            color: onScrim.withValues(alpha: 0.8),
                          ),
                        ),
                        const SizedBox(height: AppSpacings.xs),
                      ],
                      Text(
                        title,
                        style: typ.headlineXs.copyWith(color: onScrim),
                      ),
                      const SizedBox(height: AppSpacings.s),
                      Expanded(
                        child: SingleChildScrollView(
                          child: Text(
                            paragraph,
                            style: typ.body4Light.copyWith(color: onScrim),
                          ),
                        ),
                      ),
                    ],
                    if (!isLoading) ...[
                      const SizedBox(height: AppSpacings.xl),
                      LumeButton(
                        label: widget.closeLabel,
                        onPressed: widget.onClose,
                        isExpanded: true,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GradientBackground extends StatelessWidget {
  const _GradientBackground({required this.cs});

  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [cs.primary, cs.secondary],
        ),
      ),
    );
  }
}
