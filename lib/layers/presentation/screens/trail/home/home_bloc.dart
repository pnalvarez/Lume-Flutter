import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:lume/common/strings/trail_strings.dart';
import 'package:lume/layers/domain/helpers/trail_progress_calculator.dart';
import 'package:lume/layers/domain/models/game/game_trail_domain.dart';
import 'package:lume/layers/domain/models/profile/profile_domain.dart';
import 'package:lume/layers/domain/models/curiosity/curiosity_domain.dart';
import 'package:lume/layers/domain/usecases/get_daily_curiosity.dart';
import 'package:lume/layers/domain/usecases/get_game_trails.dart';
import 'package:lume/layers/domain/usecases/get_profile.dart';
import 'package:lume/layers/domain/usecases/get_trail_progress.dart';
import 'package:lume/layers/domain/usecases/mark_curiosity_seen.dart';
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
  ) : super(const HomeState()) {
    on<HomeStarted>(_onStarted);
    on<HomeCuriosityPressed>(_onCuriosityPressed);
    on<HomeTrailPressed>(_onTrailPressed);
    on<HomeNavigationHandled>(_onNavigationHandled);
    on<HomeCuriosityDialogHandled>(_onCuriosityDialogHandled);
    on<HomeCuriosityPressed>(_onCuriosityPressed);
  }

  final IGetGameTrails _getGameTrails;
  final IGetTrailProgress _getTrailProgress;
  final IGetProfile _getProfile;
  final ITrailProgressCalculator _progressCalculator;
  final IGetDailyCuriosity _getDailyCuriosity;
  final IMarkCuriositySeen _markCuriositySeen;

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

      final curiosity = await _loadCuriosity();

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
          curiosity: curiosity,
          clearCuriosity: curiosity == null,
        ),
      );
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
    emit(state.copyWith(pendingCuriosityDialog: false));
    if (curiosity == null || curiosity.opened) return;
    emit(state.copyWith(curiosity: curiosity.copyWith(opened: true)));
    try {
      await _markCuriositySeen(curiosity.id);
    } on Object {
      // Local state already reflects "seen"; the next sync can retry.
    }
  }

  void _onCuriosityPressed(
    HomeCuriosityPressed event,
    Emitter<HomeState> emit,
  ) {
    if (state.curiosity == null || state.status != HomeStatus.ready) return;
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
