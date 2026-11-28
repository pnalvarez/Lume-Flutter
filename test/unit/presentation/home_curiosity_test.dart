import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/layers/domain/helpers/trail_progress_calculator.dart';
import 'package:lume/layers/domain/models/curiosity/curiosity_domain.dart';
import 'package:lume/layers/domain/models/game/game_trail_domain.dart';
import 'package:lume/layers/domain/models/profile/profile_domain.dart';
import 'package:lume/layers/domain/models/trail/trail_progress_domain.dart';
import 'package:lume/layers/domain/usecases/get_daily_curiosity.dart';
import 'package:lume/layers/domain/usecases/get_game_trails.dart';
import 'package:lume/layers/domain/usecases/get_profile.dart';
import 'package:lume/layers/domain/usecases/get_trail_progress.dart';
import 'package:lume/layers/presentation/screens/trail/home/home_bloc.dart';
import 'package:lume/layers/presentation/screens/trail/home/home_body.dart';
import 'package:lume/layers/presentation/screens/trail/home/home_event.dart';
import 'package:lume/layers/presentation/screens/trail/home/home_state.dart';

CuriosityDomain _curiosity({String teaser = 'Teaser curto'}) => CuriosityDomain(
  id: 'c1',
  title: 'Título',
  content: 'Conteúdo   completo\ncom quebras.',
  teaser: teaser,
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

HomeBloc _bloc(Future<CuriosityDomain?> Function() curiosity) => HomeBloc(
  _Trails(),
  _Progress(),
  _Profile(),
  TrailProgressCalculator(),
  _Curiosity(curiosity),
);

void main() {
  group('HomeCuriosityUi', () {
    test('uses teaser as description', () {
      expect(
        HomeCuriosityUi.fromDomain(_curiosity()).description,
        'Teaser curto',
      );
    });

    test('falls back to collapsed content when teaser is blank', () {
      final ui = HomeCuriosityUi.fromDomain(_curiosity(teaser: '  '));
      expect(ui.description, 'Conteúdo completo com quebras.');
    });

    test('ellipsizes long text', () {
      final ui = HomeCuriosityUi.fromDomain(_curiosity(teaser: 'a' * 300));
      expect(ui.description.length, HomeCuriosityUi.excerptMaxLength + 1);
      expect(ui.description.endsWith('…'), isTrue);
    });
  });

  group('HomeBloc curiosity', () {
    test('loads curiosity on start', () async {
      final bloc = _bloc(() async => _curiosity());
      bloc.add(const HomeStarted());
      await bloc.stream.firstWhere((s) => s.status == HomeStatus.ready);
      expect(bloc.state.curiosity?.title, 'Título');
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

    test('HomeCuriosityPressed is a no-op for now', () async {
      final bloc = _bloc(() async => _curiosity());
      bloc.add(const HomeCuriosityPressed());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state, const HomeState());
      await bloc.close();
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
        HomeState(
          status: HomeStatus.ready,
          curiosity: HomeCuriosityUi.fromDomain(_curiosity()),
        ),
        onTap: () => taps++,
      );
      expect(find.text('Título'), findsOneWidget);
      expect(find.text('Teaser curto'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
      await tester.tap(find.text('Título'));
      expect(taps, 1);
    });

    testWidgets('hidden without curiosity', (tester) async {
      await pump(tester, const HomeState(status: HomeStatus.ready));
      expect(find.byType(CuriositySection), findsNothing);
    });

    testWidgets('loading state shows skeleton row', (tester) async {
      await pump(tester, const HomeState());
      expect(find.byType(CuriositySection), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 100));
    });
  });
}
