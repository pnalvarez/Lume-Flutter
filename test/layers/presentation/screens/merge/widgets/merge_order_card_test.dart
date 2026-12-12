import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_item_tile.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_order_card.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_order_strip.dart';

const _inProgress = MergeOrderCardUi(
  id: 'a',
  character: 'Luminho',
  text: 'Preciso de um lápis.',
  requirements: [
    MergeOrderRequirement(chain: 'renaissance', level: 1, have: 0, need: 1),
  ],
  coinReward: 30,
);

const _ready = MergeOrderCardUi(
  id: 'b',
  character: 'Dona Clara',
  text: 'Quero um mapa.',
  requirements: [
    MergeOrderRequirement(chain: 'europe', level: 2, have: 1, need: 1),
  ],
  coinReward: 45,
);

const _longText = MergeOrderCardUi(
  id: 'c',
  character: 'Maria Antonieta de Albuquerque e Souza',
  text:
      'Estou montando uma exposição sobre a pintura europeia e ainda me '
      'faltam várias peças para terminar o catálogo antes da inauguração, '
      'então qualquer ajuda é muito bem-vinda.',
  requirements: [
    MergeOrderRequirement(chain: 'impressionism', level: 4, have: 0, need: 1),
  ],
  coinReward: 9999,
);

Widget _host(Widget child, {double width = 360}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(width: width, child: child),
      ),
    ),
  );
}

void main() {
  group('MergeOrderRequirement', () {
    test('progress reads have/need', () {
      const requirement = MergeOrderRequirement(
        chain: 'europe',
        level: 1,
        have: 1,
        need: 3,
      );
      expect(requirement.progress, '1/3');
      expect(requirement.done, isFalse);
    });

    test('progress never goes above need', () {
      const requirement = MergeOrderRequirement(
        chain: 'europe',
        level: 1,
        have: 5,
        need: 2,
      );
      expect(requirement.progress, '2/2');
      expect(requirement.done, isTrue);
    });
  });

  group('MergeOrderCardUi.isReady', () {
    test('is false while any requirement is missing', () {
      expect(_inProgress.isReady, isFalse);
      const partly = MergeOrderCardUi(
        id: 'p',
        character: 'X',
        text: 'Y',
        requirements: [
          MergeOrderRequirement(chain: 'europe', level: 1, have: 1, need: 1),
          MergeOrderRequirement(chain: 'europe', level: 2, have: 0, need: 1),
        ],
        coinReward: 1,
      );
      expect(partly.isReady, isFalse);
    });

    test('is true when every requirement is met', () {
      expect(_ready.isReady, isTrue);
    });

    test('is false with no requirements', () {
      const empty = MergeOrderCardUi(
        id: 'e',
        character: 'X',
        text: 'Y',
        requirements: [],
        coinReward: 1,
      );
      expect(empty.isReady, isFalse);
    });
  });

  group('MergeOrderCard', () {
    testWidgets('shows the character, text, progress and reward', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const MergeOrderCard(order: _inProgress)));
      expect(find.text('Luminho'), findsOneWidget);
      expect(find.text('Preciso de um lápis.'), findsOneWidget);
      expect(find.text('0/1'), findsOneWidget);
      expect(find.text('30'), findsOneWidget);
      expect(find.byType(MergeItemTile), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
    });

    testWidgets('a ready order shows the ready mark', (tester) async {
      await tester.pumpWidget(_host(const MergeOrderCard(order: _ready)));
      expect(find.text('1/1'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    });

    testWidgets('calls onTap', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(MergeOrderCard(order: _ready, onTap: () => taps++)),
      );
      await tester.tap(find.byType(MergeOrderCard));
      expect(taps, 1);
    });

    testWidgets('long text is cut and does not overflow', (tester) async {
      await tester.pumpWidget(
        _host(const MergeOrderCard(order: _longText), width: 120),
      );
      expect(tester.takeException(), isNull);
      final text = tester.widget<Text>(find.text(_longText.text));
      expect(text.maxLines, MergeOrderCard.textMaxLines);
      expect(text.overflow, TextOverflow.ellipsis);
    });

    testWidgets('the avatar shows the first letter of the name', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const MergeOrderCard(order: _ready)));
      expect(find.text('D'), findsOneWidget);
    });
  });

  group('MergeOrderStrip', () {
    testWidgets('shows up to three orders', (tester) async {
      await tester.pumpWidget(
        _host(
          const MergeOrderStrip(
            orders: [_inProgress, _ready, _longText, _inProgress],
          ),
        ),
      );
      expect(find.byType(MergeOrderCard), findsNWidgets(3));
    });

    testWidgets('shows nothing without orders', (tester) async {
      await tester.pumpWidget(_host(const MergeOrderStrip(orders: [])));
      expect(find.byType(MergeOrderCard), findsNothing);
    });

    testWidgets('onOrderPressed gets the id of the tapped order', (
      tester,
    ) async {
      final pressed = <String>[];
      await tester.pumpWidget(
        _host(
          MergeOrderStrip(
            orders: const [_inProgress, _ready],
            onOrderPressed: pressed.add,
          ),
        ),
      );
      await tester.tap(find.text('Dona Clara'));
      await tester.tap(find.text('Luminho'));
      expect(pressed, ['b', 'a']);
    });

    testWidgets('three long orders on a narrow screen do not overflow', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const MergeOrderStrip(orders: [_longText, _longText, _longText]),
          width: 320,
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
