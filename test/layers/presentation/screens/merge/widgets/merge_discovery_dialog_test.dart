import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_discovery_dialog.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_item_art.dart';
import 'package:lume_design_system/theme/lume_theme.dart';

const _discovery = MergeDiscoveryUi(
  itemId: 'item-1',
  chain: 'renaissance',
  level: 5,
  name: 'Paleta de tintas',
  creatorOrPeriod: 'Renascimento',
  curiosity: 'Pintores misturavam as cores à mão.',
  trailId: 3,
);

Widget _host(MergeDiscoveryDialog dialog) =>
    MaterialApp(theme: lumeLightTheme(), home: Scaffold(body: dialog));

void main() {
  testWidgets('shows the banner, name, creator and curiosity', (tester) async {
    await tester.pumpWidget(
      _host(
        MergeDiscoveryDialog(
          discovery: _discovery,
          onLearnMore: () {},
          onClose: () {},
        ),
      ),
    );

    expect(find.text(mergeDiscoveryBanner), findsOneWidget);
    expect(find.text('Paleta de tintas'), findsOneWidget);
    expect(find.text('Renascimento'), findsOneWidget);
    expect(find.text('Pintores misturavam as cores à mão.'), findsOneWidget);
  });

  testWidgets('without a detail image it draws the item art', (tester) async {
    await tester.pumpWidget(
      _host(
        MergeDiscoveryDialog(
          discovery: _discovery,
          onLearnMore: () {},
          onClose: () {},
        ),
      ),
    );

    expect(find.byType(Image), findsNothing);
    expect(
      find.text(MergeEmojiArtSource.emojiFor('renaissance', 5)),
      findsOneWidget,
    );
  });

  testWidgets('the learn more button calls back when there is a trail', (
    tester,
  ) async {
    var learned = 0;
    var closed = 0;
    await tester.pumpWidget(
      _host(
        MergeDiscoveryDialog(
          discovery: _discovery,
          onLearnMore: () => learned++,
          onClose: () => closed++,
        ),
      ),
    );

    await tester.tap(find.text(mergeDiscoveryLearnMore));
    await tester.tap(find.text(mergeDiscoveryClose));

    expect(learned, 1);
    expect(closed, 1);
  });

  testWidgets('without a related trail there is no learn more button', (
    tester,
  ) async {
    const noTrail = MergeDiscoveryUi(
      itemId: 'item-2',
      chain: 'europe',
      level: 1,
      name: 'Pedra',
      creatorOrPeriod: '',
      curiosity: '',
    );
    await tester.pumpWidget(
      _host(
        MergeDiscoveryDialog(
          discovery: noTrail,
          onLearnMore: () {},
          onClose: () {},
        ),
      ),
    );

    expect(find.text(mergeDiscoveryLearnMore), findsNothing);
    expect(find.text(mergeDiscoveryClose), findsOneWidget);
    expect(find.text(mergeDiscoveryCuriosityLabel), findsNothing);
  });

  group('MergeState.currentDiscovery', () {
    const catalog = MergeCatalog(
      items: [
        MergeCatalogItem(
          id: 'a',
          generator: 'easel',
          chain: 'renaissance',
          level: 1,
          name: 'A',
          creatorOrPeriod: 'P',
          curiosity: 'C',
          detailImageRef: 'https://example.com/a.png',
          trailId: 1,
          submoduleId: 2,
        ),
        MergeCatalogItem(
          id: 'b',
          generator: 'easel',
          chain: 'renaissance',
          level: 2,
          name: 'B',
          creatorOrPeriod: 'P',
          curiosity: 'C',
          detailImageRef: 'pending-hosting',
        ),
      ],
      orders: [],
      museumStages: [],
    );

    test('is null without a queue or a catalog', () {
      expect(const MergeState().currentDiscovery, isNull);
      expect(
        const MergeState(discoveryQueue: ['a']).currentDiscovery,
        isNull,
      );
      expect(
        const MergeState(
          catalog: catalog,
          discoveryQueue: ['zzz'],
        ).currentDiscovery,
        isNull,
      );
    });

    test('maps the first queued item with its trail and image', () {
      final discovery = const MergeState(
        catalog: catalog,
        discoveryQueue: ['a', 'b'],
      ).currentDiscovery!;

      expect(discovery.name, 'A');
      expect(discovery.detailImageUrl, 'https://example.com/a.png');
      expect(discovery.hasDetailImage, isTrue);
      expect(discovery.canLearnMore, isTrue);
      expect(discovery.trailId, 1);
      expect(discovery.submoduleId, 2);
    });

    test('a reference that is not an address has no detail image', () {
      final discovery = const MergeState(
        catalog: catalog,
        discoveryQueue: ['b'],
      ).currentDiscovery!;

      expect(discovery.hasDetailImage, isFalse);
      expect(discovery.canLearnMore, isFalse);
    });
  });
}
