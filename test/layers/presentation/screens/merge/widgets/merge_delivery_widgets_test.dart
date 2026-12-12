import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/presentation/screens/merge/merge_delivery_state.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_delivery_dialog.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_delivery_notice.dart';
import 'package:lume_design_system/theme/lume_theme.dart';

const _reaction = MergeDeliveryReaction(
  character: 'Marina',
  line: mergeDeliveryReactionLine,
  coinsAwarded: 40,
  itemName: 'Mapa antigo',
  curiosity: 'Mapas antigos tinham monstros nos oceanos.',
);

Widget _host(Widget child) => MaterialApp(
  theme: lumeLightTheme(),
  home: Scaffold(body: child),
);

void main() {
  group('MergeDeliveryDialog', () {
    testWidgets('shows the line, the coins and the curiosity', (tester) async {
      await tester.pumpWidget(
        _host(MergeDeliveryDialog(reaction: _reaction, onClose: () {})),
      );
      await tester.pumpAndSettle();

      expect(find.text(mergeDeliveryTitle), findsOneWidget);
      expect(find.text(mergeDeliveryReactionLine), findsOneWidget);
      expect(find.text('+40'), findsOneWidget);
      expect(
        find.textContaining('Mapas antigos tinham monstros'),
        findsOneWidget,
      );
    });

    testWidgets('the coin amount counts up from zero', (tester) async {
      await tester.pumpWidget(
        _host(MergeDeliveryDialog(reaction: _reaction, onClose: () {})),
      );

      expect(find.text('+0'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('+40'), findsOneWidget);
    });

    testWidgets('without a curiosity only the line and the coins show', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          MergeDeliveryDialog(
            reaction: const MergeDeliveryReaction(
              character: 'Marina',
              line: mergeDeliveryReactionLine,
              coinsAwarded: 5,
            ),
            onClose: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining(mergeDeliveryCuriosityTitle), findsNothing);
      expect(find.text('+5'), findsOneWidget);
    });

    testWidgets('the continue button closes it', (tester) async {
      var closed = 0;
      await tester.pumpWidget(
        _host(
          MergeDeliveryDialog(reaction: _reaction, onClose: () => closed++),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(mergeDeliveryContinue));

      expect(closed, 1);
    });

    testWidgets('showMergeDeliveryDialog completes when it is closed', (
      tester,
    ) async {
      var done = false;
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showMergeDeliveryDialog(
                context,
                _reaction,
              ).then((_) => done = true),
              child: const Text('open'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text(mergeDeliveryTitle), findsOneWidget);

      await tester.tap(find.text(mergeDeliveryContinue));
      await tester.pumpAndSettle();

      expect(find.text(mergeDeliveryTitle), findsNothing);
      expect(done, isTrue);
    });
  });

  group('MergeDeliveryNotice', () {
    testWidgets('progress shows the message and a progress line', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const MergeDeliveryNotice(message: mergeDeliveryDelivering)),
      );

      expect(find.text(mergeDeliveryDelivering), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.byIcon(Icons.close_rounded), findsNothing);
    });

    testWidgets('a problem shows the message and closes on tap', (
      tester,
    ) async {
      var dismissed = 0;
      await tester.pumpWidget(
        _host(
          MergeDeliveryNotice(
            message: mergeDeliveryRejected,
            problem: true,
            onDismiss: () => dismissed++,
          ),
        ),
      );

      expect(find.text(mergeDeliveryRejected), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      await tester.tap(find.byIcon(Icons.close_rounded));
      expect(dismissed, 1);
    });
  });
}
