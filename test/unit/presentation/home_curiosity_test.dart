import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/common/strings/curiosity_strings.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/domain/helpers/trail_progress_calculator.dart';
import 'package:lume/layers/domain/models/curiosity/curiosity_domain.dart';
import 'package:lume/layers/domain/models/game/game_trail_domain.dart';
import 'package:lume/layers/domain/models/profile/profile_domain.dart';
import 'package:lume/layers/domain/models/trail/trail_progress_domain.dart';
import 'package:lume/layers/domain/usecases/get_daily_curiosity.dart';
import 'package:lume/layers/domain/usecases/get_game_trails.dart';
import 'package:lume/layers/domain/usecases/get_profile.dart';
import 'package:lume/layers/domain/usecases/mark_curiosity_seen.dart';
import 'package:lume/layers/domain/usecases/get_trail_progress.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_entry_items.dart';
import 'package:lume/layers/presentation/screens/trail/home/home_bloc.dart';
import '../../helpers/fake_remote_config.dart';
import '../../helpers/fake_curiosity_analytics.dart';
import '../../helpers/fake_push_prompt.dart';
import 'package:lume/layers/presentation/screens/trail/home/home_body.dart';
import 'package:lume/layers/presentation/screens/trail/home/home_event.dart';
import 'package:lume/layers/presentation/screens/trail/home/home_state.dart';

CuriosityDomain _curiosity({String title = 'Título'}) => CuriosityDomain(
  id: 'c1',
  title: title,
  content: 'Conteúdo   completo\ncom quebras.',
  teaser: 'Teaser curto',
  opened: false,
);

class _Trails implements IGetGameTrails {
  @override
  Future<List<GameTrailDomain>> call({bool forceRefresh = false}) async => [];
}

class _Progress implements IGetTrailProgress {
  @override
  Future<TrailProgressDomain> call({bool forceRefresh = false}) async =>
      const TrailProgressDomain();
}

class _Profile implements IGetProfile {
  @override
  Future<ProfileDomain> call({bool forceRefresh = false}) =>
      Future.error(StateError('no profile'));
}

class _Curiosity implements IGetDailyCuriosity {
  _Curiosity(this.result);

  final Future<CuriosityDomain?> Function() result;

  @override
  Future<CuriosityDomain?> call({DateTime? now}) => result();
}

class _Mark implements IMarkCuriositySeen {
  @override
  Future<void> call(String curiosityId) async {}
}

HomeBloc _bloc(
  Future<CuriosityDomain?> Function() curiosity, {
  FakeRemoteConfig? remoteConfig,
}) {
  final prompt = FakePushPrompt(seen: true);
  return HomeBloc(
    _Trails(),
    _Progress(),
    _Profile(),
    TrailProgressCalculator(),
    _Curiosity(curiosity),
    _Mark(),
    prompt.hasSeen,
    prompt.markSeen,
    prompt.getPermission,
    prompt.request,
    prompt.register,
    FakeCuriosityAnalytics(),
    remoteConfig ?? FakeRemoteConfig(),
  );
}

void main() {
  group('HomeCuriosityUi', () {
    test('keeps only the trimmed title', () {
      final ui = HomeCuriosityUi.fromDomain(_curiosity(title: '  Roma  '))!;
      expect(ui.id, 'c1');
      expect(ui.title, 'Roma');
    });

    test('is null when the title is blank', () {
      expect(HomeCuriosityUi.fromDomain(_curiosity(title: '  ')), isNull);
    });
  });

  group('HomeBloc curiosity', () {
    test('loads curiosity on start', () async {
      final bloc = _bloc(() async => _curiosity());
      bloc.add(const HomeStarted());
      // Curiosity loads right after Home is ready, so it never delays Home.
      await bloc.stream.firstWhere((s) => s.curiosity != null);
      expect(bloc.state.status, HomeStatus.ready);
      expect(bloc.state.curiosity?.title, 'Título');
      expect(bloc.state.curiosityRow?.title, 'Título');
      await bloc.close();
    });

    test('null curiosity leaves Home ready without it', () async {
      final bloc = _bloc(() async => null);
      bloc.add(const HomeStarted());
      await bloc.stream.firstWhere((s) => s.status == HomeStatus.ready);
      expect(bloc.state.curiosity, isNull);
      await bloc.close();
    });

    test('curiosity failure does not break Home', () async {
      final bloc = _bloc(() => Future.error(StateError('boom')));
      bloc.add(const HomeStarted());
      final done = await bloc.stream.firstWhere(
        (s) => s.status != HomeStatus.loading,
      );
      expect(done.status, HomeStatus.ready);
      expect(done.curiosity, isNull);
      await bloc.close();
    });
  });

  group('HomeBloc Lume Merge', () {
    test('shows the Merge card when lume_merge_enabled is on', () async {
      final bloc = _bloc(
        () async => null,
        remoteConfig: FakeRemoteConfig(lumeMerge: true),
      );
      bloc.add(const HomeStarted());
      await bloc.stream.firstWhere((s) => s.status == HomeStatus.ready);
      expect(bloc.state.showMerge, isTrue);
      expect(bloc.state.showMergeCard, isTrue);
      await bloc.close();
    });

    test('hides the Merge card when lume_merge_enabled is off', () async {
      final bloc = _bloc(() async => null);
      bloc.add(const HomeStarted());
      await bloc.stream.firstWhere((s) => s.status == HomeStatus.ready);
      expect(bloc.state.showMerge, isFalse);
      expect(bloc.state.showMergeCard, isFalse);
      await bloc.close();
    });

    test('the card needs Home to be ready', () {
      expect(const HomeState(showMerge: true).showMergeCard, isFalse);
      expect(
        const HomeState(
          status: HomeStatus.ready,
          showMerge: true,
        ).showMergeCard,
        isTrue,
      );
    });
  });

  group('HomeBody Lume Merge', () {
    Future<void> pump(
      WidgetTester tester,
      HomeState state, {
      VoidCallback? onMerge,
    }) {
      return tester.pumpWidget(
        MaterialApp(
          home: HomeBody(
            state: state,
            onRetry: () {},
            onTrailPressed: (_) {},
            onCuriosityPressed: () {},
            onMergePressed: onMerge,
          ),
        ),
      );
    }

    testWidgets('shows the card and opens Merge when the flag is on', (
      tester,
    ) async {
      var taps = 0;
      await pump(
        tester,
        const HomeState(status: HomeStatus.ready, showMerge: true),
        onMerge: () => taps++,
      );
      expect(find.byType(MergeHomeCard), findsOneWidget);
      expect(find.text(mergeHomeCardTitle), findsOneWidget);
      await tester.tap(find.text(mergeHomeCardTitle));
      expect(taps, 1);
    });

    testWidgets('shows nothing when the flag is off', (tester) async {
      await pump(tester, const HomeState(status: HomeStatus.ready));
      expect(find.byType(MergeHomeCard), findsNothing);
      expect(find.text(mergeHomeCardTitle), findsNothing);
    });

    testWidgets('does not show over the loading state', (tester) async {
      await pump(tester, const HomeState(showMerge: true));
      expect(find.byType(MergeHomeCard), findsNothing);
      await tester.pump(const Duration(milliseconds: 100));
    });
  });

  group('HomeBody curiosity', () {
    Future<void> pump(
      WidgetTester tester,
      HomeState state, {
      VoidCallback? onTap,
    }) {
      return tester.pumpWidget(
        MaterialApp(
          home: HomeBody(
            state: state,
            onRetry: () {},
            onTrailPressed: (_) {},
            onCuriosityPressed: onTap ?? () {},
          ),
        ),
      );
    }

    testWidgets('shows row with chevron and fires callback', (tester) async {
      var taps = 0;
      await pump(
        tester,
        HomeState(status: HomeStatus.ready, curiosity: _curiosity()),
        onTap: () => taps++,
      );
      expect(find.text(curiosityHomeSectionTitle), findsOneWidget);
      expect(find.text('Curiosidade do dia'), findsOneWidget);
      expect(find.text('Título'), findsOneWidget);
      expect(find.byIcon(Icons.lightbulb_outline_rounded), findsOneWidget);
      expect(find.text('Teaser curto'), findsNothing);
      expect(find.textContaining('Conteúdo'), findsNothing);
      expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
      await tester.tap(find.text('Curiosidade do dia'));
      expect(taps, 1);
    });

    testWidgets('hidden without curiosity', (tester) async {
      await pump(tester, const HomeState(status: HomeStatus.ready));
      expect(find.byType(CuriositySection), findsNothing);
      expect(find.text(curiosityHomeSectionTitle), findsNothing);
    });

    testWidgets('loading state shows skeleton row', (tester) async {
      await pump(tester, const HomeState());
      expect(find.byType(CuriositySection), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 100));
    });
  });
}
