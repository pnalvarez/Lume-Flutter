import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/presentation/screens/merge/album/merge_album_body.dart';
import 'package:lume/layers/presentation/screens/merge/album/merge_album_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume_design_system/molecules/buttons/lume_button.dart';
import 'package:lume_design_system/theme/lume_theme.dart';

final _catalog = MergeCatalog(
  items: [
    for (final chain in ['renaissance', 'impressionism'])
      for (var level = 1; level <= 8; level++)
        MergeCatalogItem(
          id: '$chain-$level',
          generator: 'easel',
          chain: chain,
          level: level,
          name: 'Item $chain $level',
          creatorOrPeriod: 'Período',
          curiosity: 'Curiosidade',
        ),
  ],
  orders: const [],
  museumStages: const [],
);

MergeAlbumState _ready({Set<String> found = const {}}) {
  final now = DateTime.utc(2026, 12, 13);
  return MergeAlbumState(
    status: MergeStatus.ready,
    catalog: _catalog,
    player: MergePlayerState(
      boardSnapshot: const {},
      energy: 10,
      energyMax: 100,
      energyUpdatedAt: now,
      energyRegenSeconds: 120,
      coins: 0,
      museumStage: 1,
      orders: const [],
      discoveries: [
        for (final id in found) MergeDiscovery(itemId: id, discoveredAt: now),
      ],
      serverTime: now,
    ),
  );
}

Widget _host(MergeAlbumBody body) =>
    MaterialApp(theme: lumeLightTheme(), home: body);

/// A phone-sized, tall surface: the slots stay small and every collection
/// is built, so the finders below see the whole list.
void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// The slot whose semantics label is [label].
Finder _slot(String label) => find.byWidgetPredicate(
  (widget) => widget is Semantics && widget.properties.label == label,
);

void main() {
  testWidgets('ready shows the collections with their progress counts', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(
      _host(
        MergeAlbumBody(
          state: _ready(
            found: {
              'renaissance-1',
              'renaissance-2',
              'renaissance-3',
              'impressionism-1',
              'impressionism-2',
              'impressionism-3',
              'impressionism-4',
              'impressionism-5',
            },
          ),
          onBack: () {},
        ),
      ),
    );

    expect(find.text(mergeAlbumTitle), findsOneWidget);
    expect(find.text(mergeAlbumCollectionRenaissance), findsOneWidget);
    expect(find.text(mergeAlbumCollectionImpressionism), findsOneWidget);
    expect(find.text('3/8'), findsOneWidget);
    expect(find.text('5/8'), findsOneWidget);
    expect(find.text('8/16'), findsOneWidget);
  });

  testWidgets('a locked slot says not found yet and never shows the name', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(
      _host(
        MergeAlbumBody(
          state: _ready(found: {'renaissance-1'}),
          onBack: () {},
          onItemTap: (_) {},
        ),
      ),
    );

    expect(find.byIcon(Icons.lock_outline_rounded), findsNWidgets(15));
    expect(_slot(mergeAlbumNotFound), findsNWidgets(15));
    expect(_slot('Item renaissance 2'), findsNothing);
    expect(_slot('Item renaissance 1'), findsOneWidget);
  });

  testWidgets('tapping a found slot reports its item id', (tester) async {
    _phone(tester);
    final taps = <String>[];
    await tester.pumpWidget(
      _host(
        MergeAlbumBody(
          state: _ready(found: {'renaissance-1'}),
          onBack: () {},
          onItemTap: taps.add,
        ),
      ),
    );

    await tester.tap(_slot('Item renaissance 1'));

    expect(taps, ['renaissance-1']);
  });

  testWidgets('tapping a locked slot does nothing', (tester) async {
    _phone(tester);
    final taps = <String>[];
    await tester.pumpWidget(
      _host(
        MergeAlbumBody(
          state: _ready(found: {'renaissance-1'}),
          onBack: () {},
          onItemTap: taps.add,
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.lock_outline_rounded).first);

    expect(taps, isEmpty);
  });

  testWidgets('an album without collections says so', (tester) async {
    final ready = _ready();
    await tester.pumpWidget(
      _host(
        MergeAlbumBody(
          state: MergeAlbumState(
            status: MergeStatus.ready,
            player: ready.player,
            catalog: const MergeCatalog(
              items: [],
              orders: [],
              museumStages: [],
            ),
          ),
          onBack: () {},
        ),
      ),
    );

    expect(find.text(mergeAlbumEmpty), findsOneWidget);
  });

  testWidgets('back reports the tap on the header', (tester) async {
    var backs = 0;
    await tester.pumpWidget(
      _host(MergeAlbumBody(state: _ready(), onBack: () => backs++)),
    );

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));

    expect(backs, 1);
  });

  testWidgets('loading shows no collection', (tester) async {
    await tester.pumpWidget(
      _host(MergeAlbumBody(state: const MergeAlbumState(), onBack: () {})),
    );

    expect(find.text(mergeAlbumCollectionRenaissance), findsNothing);
  });

  testWidgets('error shows the message and retries', (tester) async {
    var retries = 0;
    await tester.pumpWidget(
      _host(
        MergeAlbumBody(
          state: const MergeAlbumState(status: MergeStatus.error),
          onBack: () {},
          onRetry: () => retries++,
        ),
      ),
    );

    expect(find.text(mergeLoadError), findsOneWidget);
    await tester.tap(find.widgetWithText(LumeButton, mergeRetry));

    expect(retries, 1);
  });

  testWidgets('offline says Merge needs a connection and retries', (
    tester,
  ) async {
    var retries = 0;
    await tester.pumpWidget(
      _host(
        MergeAlbumBody(
          state: const MergeAlbumState(status: MergeStatus.offline),
          onBack: () {},
          onRetry: () => retries++,
        ),
      ),
    );

    expect(find.text(mergeOfflineTitle), findsOneWidget);
    expect(find.text(mergeOfflineMessage), findsOneWidget);
    await tester.tap(find.widgetWithText(LumeButton, mergeRetry));

    expect(retries, 1);
  });
}
