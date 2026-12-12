import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_item_art.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_item_tile.dart';
import 'package:lume_design_system/atoms/merge/merge_tokens.dart';
import 'package:lume_design_system/molecules/tiles/board_tile.dart';

const _chains = ['renaissance', 'impressionism', 'europe', 'americas'];

Widget _host(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: Center(child: SizedBox(width: 72, height: 72, child: child)),
    ),
  );
}

class _FakeArt implements MergeItemArtSource {
  const _FakeArt();

  @override
  Widget build(
    BuildContext context, {
    required String chain,
    required int level,
    required double size,
  }) {
    return Text('art-$chain-$level');
  }
}

void main() {
  group('MergeItemTile', () {
    testWidgets('renders every state', (tester) async {
      for (final state in MergeItemTileState.values) {
        await tester.pumpWidget(
          _host(MergeItemTile(chain: 'europe', level: 4, state: state)),
        );
        expect(find.byType(MergeItemTile), findsOneWidget);
        expect(find.text('4'), findsOneWidget);
      }
    });

    testWidgets('renders every level of every chain', (tester) async {
      for (final chain in _chains) {
        for (var l = AppMerge.minLevel; l <= AppMerge.maxLevel; l++) {
          await tester.pumpWidget(_host(MergeItemTile(chain: chain, level: l)));
          expect(find.text('$l'), findsOneWidget);
          expect(
            find.text(MergeEmojiArtSource.emojiFor(chain, l)),
            findsOneWidget,
          );
        }
      }
    });

    testWidgets('calls onTap and onLongPress', (tester) async {
      var taps = 0;
      var longPresses = 0;
      await tester.pumpWidget(
        _host(
          MergeItemTile(
            chain: 'renaissance',
            level: 1,
            onTap: () => taps++,
            onLongPress: () => longPresses++,
          ),
        ),
      );
      await tester.tap(find.byType(MergeItemTile));
      await tester.longPress(find.byType(MergeItemTile));
      expect(taps, 1);
      expect(longPresses, 1);
    });

    testWidgets('draws art from the given source', (tester) async {
      await tester.pumpWidget(
        _host(
          const MergeItemTile(
            chain: 'americas',
            level: 7,
            artSource: _FakeArt(),
          ),
        ),
      );
      expect(find.text('art-americas-7'), findsOneWidget);
    });

    testWidgets('scales up only while dragging', (tester) async {
      Future<double> scaleOf(MergeItemTileState state) async {
        await tester.pumpWidget(
          _host(MergeItemTile(chain: 'europe', level: 2, state: state)),
        );
        await tester.pumpAndSettle();
        return tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;
      }

      expect(await scaleOf(MergeItemTileState.idle), 1);
      expect(
        await scaleOf(MergeItemTileState.dragging),
        BoardTile.draggingScale,
      );
    });

    testWidgets('uses a thicker border when selected', (tester) async {
      double borderOf(WidgetTester t) {
        final box = t.widget<AnimatedContainer>(find.byType(AnimatedContainer));
        final decoration = box.decoration! as BoxDecoration;
        return (decoration.border! as Border).top.width;
      }

      await tester.pumpWidget(
        _host(const MergeItemTile(chain: 'europe', level: 2)),
      );
      expect(borderOf(tester), BoardTile.borderThin);

      await tester.pumpWidget(
        _host(
          const MergeItemTile(
            chain: 'europe',
            level: 2,
            state: MergeItemTileState.selected,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(borderOf(tester), BoardTile.borderThick);
    });

    testWidgets('renders a chain the catalog does not know', (tester) async {
      await tester.pumpWidget(
        _host(const MergeItemTile(chain: 'unknown', level: 1)),
      );
      expect(find.text(MergeEmojiArtSource.fallback), findsOneWidget);
    });
  });

  group('MergeEmojiArtSource', () {
    test('has a distinct emoji for each of the 32 catalog items', () {
      final seen = <String>{};
      for (final chain in _chains) {
        for (var l = AppMerge.minLevel; l <= AppMerge.maxLevel; l++) {
          final emoji = MergeEmojiArtSource.emojiFor(chain, l);
          expect(emoji, isNot(MergeEmojiArtSource.fallback));
          seen.add(emoji);
        }
      }
      expect(seen.length, 32);
    });
  });

  group('MergeItemTile.accentForChain', () {
    test('maps art and geography chains', () {
      final art = AppMerge.Chain.art.accent;
      final geography = AppMerge.Chain.geography.accent;
      expect(MergeItemTile.accentForChain('renaissance')?.accent, art);
      expect(MergeItemTile.accentForChain('impressionism')?.accent, art);
      expect(MergeItemTile.accentForChain('europe')?.accent, geography);
      expect(MergeItemTile.accentForChain('americas')?.accent, geography);
    });

    test('returns null for an unknown chain', () {
      expect(MergeItemTile.accentForChain('unknown'), isNull);
    });
  });
}
