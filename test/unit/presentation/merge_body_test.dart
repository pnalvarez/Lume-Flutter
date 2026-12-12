import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/presentation/screens/merge/merge_body.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume_design_system/theme/lume_theme.dart';

void main() {
  testWidgets('ready state shows the coming soon message', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lumeLightTheme(),
        home: MergeBody(
          state: const MergeState(status: MergeStatus.ready),
          onBack: () {},
        ),
      ),
    );

    expect(find.text(mergeTitle), findsOneWidget);
    expect(find.text(mergeComingSoon), findsOneWidget);
  });
}
