import 'package:flutter/material.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume_design_system/atoms/typography/typography.dart' as typ;
import 'package:lume_design_system/molecules/loaders/display_as_loader.dart';
import 'package:lume_design_system/organisms/navigation/page_header.dart';

/// Lume Merge shell chrome. No Bloc, router, or GetIt — safe for Widgetbook.
class MergeBody extends StatelessWidget {
  const MergeBody({super.key, required this.state, required this.onBack});

  final MergeState state;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: cs.surface,
      appBar: PageHeader(title: mergeTitle, onBack: onBack),
      body: SafeArea(
        child: Center(
          child: DisplayAsLoader(
            enabled: state.isLoading,
            child: Text(
              mergeComingSoon,
              textAlign: TextAlign.center,
              style: typ.body4Light.copyWith(color: cs.onSurfaceVariant),
            ),
          ),
        ),
      ),
    );
  }
}
