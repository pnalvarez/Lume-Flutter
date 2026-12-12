import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume_design_system/molecules/tiles/board_tile.dart';

Widget _host(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: Center(child: SizedBox(width: 72, height: 72, child: child)),
    ),
  );
}

void main() {
  group('BoardTile', () {
    testWidgets('renders child and badge in every state', (tester) async {
      for (final state in BoardTileState.values) {
        await tester.pumpWidget(
          _host(
            BoardTile(
              state: state,
              badge: const Text('3'),
              child: const Icon(Icons.star),
            ),
          ),
        );
        expect(find.byIcon(Icons.star), findsOneWidget);
        expect(find.text('3'), findsOneWidget);
      }
    });

    testWidgets('calls onTap and onLongPress', (tester) async {
      var taps = 0;
      var longPresses = 0;
      await tester.pumpWidget(
        _host(
          BoardTile(
            onTap: () => taps++,
            onLongPress: () => longPresses++,
            child: const Icon(Icons.star),
          ),
        ),
      );
      await tester.tap(find.byType(BoardTile));
      await tester.longPress(find.byType(BoardTile));
      expect(taps, 1);
      expect(longPresses, 1);
    });

    testWidgets('scales up only while dragging', (tester) async {
      Future<double> scaleOf(BoardTileState state) async {
        await tester.pumpWidget(
          _host(BoardTile(state: state, child: const Icon(Icons.star))),
        );
        await tester.pumpAndSettle();
        return tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;
      }

      expect(await scaleOf(BoardTileState.idle), 1);
      expect(await scaleOf(BoardTileState.dragging), BoardTile.draggingScale);
    });

    testWidgets('only highlighted shows the sparkle', (tester) async {
      await tester.pumpWidget(_host(const BoardTile(child: Icon(Icons.star))));
      expect(find.byIcon(Icons.auto_awesome_rounded), findsNothing);
      await tester.pumpWidget(
        _host(
          const BoardTile(
            state: BoardTileState.highlighted,
            child: Icon(Icons.star),
          ),
        ),
      );
      expect(find.byIcon(Icons.auto_awesome_rounded), findsOneWidget);
    });

    testWidgets('uses a thicker border when selected', (tester) async {
      double borderOf(WidgetTester t) {
        final box = t.widget<AnimatedContainer>(find.byType(AnimatedContainer));
        final decoration = box.decoration! as BoxDecoration;
        return (decoration.border! as Border).top.width;
      }

      await tester.pumpWidget(_host(const BoardTile(child: Icon(Icons.star))));
      expect(borderOf(tester), BoardTile.borderThin);

      await tester.pumpWidget(
        _host(
          const BoardTile(
            state: BoardTileState.selected,
            child: Icon(Icons.star),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(borderOf(tester), BoardTile.borderThick);
    });
  });
}
