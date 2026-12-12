import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:lume/common/strings/trail_strings.dart';
import 'package:lume/core/analytics/curiosity_analytics.dart';
import 'package:lume/core/remote_config/remote_config.dart';
import 'package:lume/layers/domain/helpers/trail_progress_calculator.dart';
import 'package:lume/layers/domain/models/game/game_trail_domain.dart';
import 'package:lume/layers/domain/models/profile/profile_domain.dart';
import 'package:lume/layers/domain/models/curiosity/curiosity_domain.dart';
import 'package:lume/layers/domain/models/push/notification_permission.dart';
import 'package:lume/layers/domain/usecases/get_daily_curiosity.dart';
import 'package:lume/layers/domain/usecases/get_notification_permission.dart';
import 'package:lume/layers/domain/usecases/get_game_trails.dart';
import 'package:lume/layers/domain/usecases/get_profile.dart';
import 'package:lume/layers/domain/usecases/get_trail_progress.dart';
import 'package:lume/layers/domain/usecases/has_seen_push_prompt.dart';
import 'package:lume/layers/domain/usecases/mark_curiosity_seen.dart';
import 'package:lume/layers/domain/usecases/mark_push_prompt_seen.dart';
import 'package:lume/layers/domain/usecases/register_push_device.dart';
import 'package:lume/layers/domain/usecases/request_push_permission.dart';
import 'package:lume/layers/presentation/screens/trail/home/home_event.dart';
import 'package:lume/layers/presentation/screens/trail/home/home_state.dart';

@injectable
final class HomeBloc extends Bloc<HomeEvent, HomeState> {
  HomeBloc(
    this._getGameTrails,
    this._getTrailProgress,
    this._getProfile,
    this._progressCalculator,
    this._getDailyCuriosity,
    this._markCuriositySeen,
    this._hasSeenPushPrompt,
    this._markPushPromptSeen,
    this._getNotificationPermission,
    this._requestPushPermission,
    this._registerPushDevice,
    this._analytics,
    this._remoteConfig,
  ) : super(const HomeState()) {
    on<HomeStarted>(_onStarted);
    on<HomeCuriosityPressed>(_onCuriosityPressed);
    on<HomeTrailPressed>(_onTrailPressed);
    on<HomeNavigationHandled>(_onNavigationHandled);
    on<HomeCuriosityDialogHandled>(_onCuriosityDialogHandled);
    on<HomePushPromptShown>(_onPushPromptShown);
    on<HomePushPromptAnswered>(_onPushPromptAnswered);
    on<HomeCuriosityDialogShown>(_onCuriosityDialogShown);
  }

  final IGetGameTrails _getGameTrails;
  final IGetTrailProgress _getTrailProgress;
  final IGetProfile _getProfile;
  final ITrailProgressCalculator _progressCalculator;
  final IGetDailyCuriosity _getDailyCuriosity;
  final IMarkCuriositySeen _markCuriositySeen;
  final IHasSeenPushPrompt _hasSeenPushPrompt;
  final IMarkPushPromptSeen _markPushPromptSeen;
  final IGetNotificationPermission _getNotificationPermission;
  final IRequestPushPermission _requestPushPermission;
  final IRegisterPushDevice _registerPushDevice;
  final ICuriosityAnalytics _analytics;
  final IRemoteConfig _remoteConfig;

  /// The next dialog was asked for by tapping the Home card.
  var _openedFromCard = false;

  Future<void> _onStarted(HomeStarted event, Emitter<HomeState> emit) async {
    emit(state.copyWith(status: HomeStatus.loading, clearError: true));
    try {
      final trails = await _getGameTrails(forceRefresh: event.forceRefresh);
      final progress = await _getTrailProgress(
        forceRefresh: event.forceRefresh,
      );
      ProfileDomain? profile;
      try {
        profile = await _getProfile(forceRefresh: event.forceRefresh);
      } on Object {
        profile = null;
      }

      final pairScores = _progressCalculator.pairScoresById(
        progress.pairProgress,
      );
      final cards = [
        for (final GameTrailDomain trail in trails)
          HomeTrailCardUi.fromDomain(
            trail: trail,
            pairScores: pairScores,
            progressCalculator: _progressCalculator,
          ),
      ];

      emit(
        state.copyWith(
          status: HomeStatus.ready,
          greetingName: _greetingName(
            fullName: profile?.fullName,
            email: profile?.email,
          ),
          trails: cards,
          showMerge: _remoteConfig.lumeMergeEnabled,
        ),
      );
      if (!_remoteConfig.dailyCuriosityEnabled) {
        // Feature off: no row, no dialog, no push prompt, no assignment call.
        emit(state.copyWith(clearCuriosity: true, pendingPushPrompt: false));
        return;
      }
      // First, so the curiosity dialog queues behind it on the first open.
      await _loadPushPrompt(emit);
      await _loadCuriosity(emit);
    } on Object {
      emit(
        state.copyWith(
          status: HomeStatus.error,
          errorMessage: trailHomeLoadError,
        ),
      );
    }
  }

  /// Asks once, and only while the OS can still show its own prompt.
  Future<void> _loadPushPrompt(Emitter<HomeState> emit) async {
    if (state.pendingPushPrompt || state.isHandlingPushPrompt) return;
    try {
      if (await _hasSeenPushPrompt()) return;
      final permission = await _getNotificationPermission();
      if (permission != NotificationPermission.notDetermined) return;
    } on Object {
      return;
    }
    emit(state.copyWith(pendingPushPrompt: true));
  }

  void _onPushPromptShown(HomePushPromptShown event, Emitter<HomeState> emit) {
    _analytics.pushPromptShown();
  }

  Future<void> _onPushPromptAnswered(
    HomePushPromptAnswered event,
    Emitter<HomeState> emit,
  ) async {
    if (!state.pendingPushPrompt || state.isHandlingPushPrompt) return;
    emit(state.copyWith(isHandlingPushPrompt: true));
    try {
      // First: whatever happens next, the user is never asked again.
      await _markPushPromptSeen();
      if (!event.allow) {
        _analytics.pushPromptResult(PushPromptResult.notNow);
      } else if (await _requestPushPermission()) {
        _analytics.pushPromptResult(PushPromptResult.allowed);
        await _registerPushDevice();
      } else {
        _analytics.pushPromptResult(PushPromptResult.systemDenied);
      }
    } on Object {
      // Best effort: the push coordinator registers again on resume.
    }
    emit(state.copyWith(pendingPushPrompt: false, isHandlingPushPrompt: false));
  }

  /// Curiosity is best effort: a failure must never break Home.
  Future<void> _loadCuriosity(Emitter<HomeState> emit) async {
    CuriosityDomain? curiosity;
    try {
      curiosity = await _getDailyCuriosity();
    } on Object {
      return;
    }
    if (curiosity == null) return;
    final alreadyShowing =
        state.pendingCuriosityDialog && state.curiosity?.id == curiosity.id;
    emit(
      state.copyWith(
        curiosity: curiosity,
        pendingCuriosityDialog: alreadyShowing || !curiosity.opened,
      ),
    );
  }

  Future<void> _onCuriosityDialogHandled(
    HomeCuriosityDialogHandled event,
    Emitter<HomeState> emit,
  ) async {
    final curiosity = state.curiosity;
    _analytics.curiosityDialogDismissed();
    emit(state.copyWith(pendingCuriosityDialog: false));
    if (curiosity == null || curiosity.opened) return;
    emit(state.copyWith(curiosity: curiosity.copyWith(opened: true)));
    try {
      await _markCuriositySeen(curiosity.id);
    } on Object {
      // Local state already reflects "seen"; the next sync can retry.
    }
  }

  void _onCuriosityDialogShown(
    HomeCuriosityDialogShown event,
    Emitter<HomeState> emit,
  ) {
    final curiosity = state.curiosity;
    if (curiosity == null) return;
    _analytics.curiosityDialogShown(curiosity.id, fromCardTap: _openedFromCard);
    _openedFromCard = false;
  }

  void _onCuriosityPressed(
    HomeCuriosityPressed event,
    Emitter<HomeState> emit,
  ) {
    final curiosity = state.curiosity;
    if (curiosity == null || state.status != HomeStatus.ready) return;
    _analytics.curiosityCardTapped(curiosity.id);
    _openedFromCard = true;
    emit(state.copyWith(pendingCuriosityDialog: true));
  }

  void _onTrailPressed(HomeTrailPressed event, Emitter<HomeState> emit) {
    emit(state.copyWith(selectedTrailId: event.trailId));
  }

  void _onNavigationHandled(
    HomeNavigationHandled event,
    Emitter<HomeState> emit,
  ) {
    emit(state.copyWith(clearSelectedTrail: true));
  }

  static String _greetingName({String? fullName, String? email}) {
    final fromName = fullName?.trim().split(RegExp(r'\s+')).firstOrNull;
    if (fromName != null && fromName.isNotEmpty) return fromName;
    final fromEmail = email?.trim().split('@').firstOrNull;
    if (fromEmail != null && fromEmail.isNotEmpty) return fromEmail;
    return trailHomeGreetingFallback;
  }
}
