import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lume/app/navigation/app_router.gr.dart';
import 'package:lume/common/strings/trail_strings.dart';
import 'package:lume/core/di/di.dart';
import 'package:lume/layers/presentation/screens/trail/home/home_bloc.dart';
import 'package:lume/layers/presentation/screens/trail/home/home_body.dart';
import 'package:lume/layers/presentation/screens/trail/home/home_event.dart';
import 'package:lume/layers/presentation/screens/trail/home/home_state.dart';
import 'package:lume/layers/presentation/screens/trail/home/push_prompt_dialog.dart';
import 'package:lume/layers/presentation/shared/blocking_overlay_gate.dart';
import 'package:lume_design_system/organisms/dialogs/curiosity_dialog.dart';

@RoutePage()
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<HomeBloc>()..add(const HomeStarted()),
      child: const _HomeView(),
    );
  }
}

class _HomeView extends StatefulWidget {
  const _HomeView();

  @override
  State<_HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<_HomeView> {
  var _curiosityShowing = false;
  var _pushPromptShowing = false;

  Future<void> _presentPushPrompt() async {
    if (_pushPromptShowing) return;
    _pushPromptShowing = true;
    final bloc = context.read<HomeBloc>();
    // Never stack over the level-up dialog (or any other app-level modal).
    await BlockingOverlayGate.waitUntilIdle();
    if (!mounted) {
      _pushPromptShowing = false;
      return;
    }
    bloc.add(const HomePushPromptShown());
    final allow = await showPushPromptDialog(context);
    _pushPromptShowing = false;
    bloc.add(HomePushPromptAnswered(allow: allow));
  }

  Future<void> _presentCuriosity(HomeState state) async {
    final curiosity = state.curiosity;
    if (curiosity == null || _curiosityShowing) return;
    _curiosityShowing = true;
    final bloc = context.read<HomeBloc>();
    // Never stack over the level-up dialog (or any other app-level modal).
    await BlockingOverlayGate.waitUntilIdle();
    if (!mounted) return;
    bloc.add(const HomeCuriosityDialogShown());
    // Barrier tap / back resolve the future too: any dismissal counts as seen.
    await showDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (ctx) => CuriosityDialog(
        eyebrow: trailHomeCuriosityEyebrow,
        title: curiosity.title,
        paragraph: curiosity.content,
        imageUrl: curiosity.imageUrl,
        closeLabel: trailHomeCuriosityClose,
        onClose: () => Navigator.of(ctx).pop(),
      ),
    );
    _curiosityShowing = false;
    bloc.add(const HomeCuriosityDialogHandled());
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<HomeBloc, HomeState>(
          listenWhen: (previous, current) =>
              !previous.shouldShowPushPrompt && current.shouldShowPushPrompt,
          listener: (context, state) => unawaited(_presentPushPrompt()),
        ),
        BlocListener<HomeBloc, HomeState>(
          listenWhen: (previous, current) =>
              !previous.shouldShowCuriosityDialog &&
              current.shouldShowCuriosityDialog,
          listener: (context, state) => unawaited(_presentCuriosity(state)),
        ),
        _navigationListener(),
      ],
      child: _content(),
    );
  }

  BlocListener<HomeBloc, HomeState> _navigationListener() {
    return BlocListener<HomeBloc, HomeState>(
      listenWhen: (previous, current) =>
          previous.selectedTrailId != current.selectedTrailId,
      listener: (context, state) async {
        final trailId = state.selectedTrailId;
        if (trailId == null) return;
        context.read<HomeBloc>().add(const HomeNavigationHandled());
        await context.router.push(TrailDetailRoute(trailId: trailId));
        if (!context.mounted) return;
        context.read<HomeBloc>().add(const HomeStarted(forceRefresh: true));
      },
    );
  }

  Widget _content() {
    return BlocBuilder<HomeBloc, HomeState>(
      builder: (context, state) {
        return HomeBody(
          state: state,
          onRetry: () {
            context.read<HomeBloc>().add(const HomeStarted(forceRefresh: true));
          },
          onCuriosityPressed: () {
            context.read<HomeBloc>().add(const HomeCuriosityPressed());
          },
          onTrailPressed: (trailId) {
            context.read<HomeBloc>().add(HomeTrailPressed(trailId));
          },
          onMergePressed: () => context.router.push(const MergeRoute()),
        );
      },
    );
  }
}
