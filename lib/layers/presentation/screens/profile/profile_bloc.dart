import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:lume/common/strings/profile_strings.dart';
import 'package:lume/core/analytics/analytics.dart';
import 'package:lume/core/remote_config/remote_config.dart';
import 'package:lume/layers/domain/usecases/get_profile.dart';
import 'package:lume/layers/domain/usecases/sign_out.dart';
import 'package:lume/layers/presentation/screens/profile/profile_event.dart';
import 'package:lume/layers/presentation/screens/profile/profile_state.dart';
import 'package:lume/layers/presentation/shared/auth_messages.dart';

@injectable
final class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  ProfileBloc(
    this._getProfile,
    this._signOut,
    this._analytics,
    this._remoteConfig,
  ) : super(const ProfileState()) {
    on<ProfileStarted>(_onStarted);
    on<ProfileSignOutPressed>(_onSignOutPressed);
    on<ProfileSettingsPressed>(_onSettingsPressed);
    on<ProfileNavigationHandled>(_onNavigationHandled);
  }

  final IGetProfile _getProfile;
  final ISignOut _signOut;
  final IAnalytics _analytics;
  final IRemoteConfig _remoteConfig;

  Future<void> _onStarted(
    ProfileStarted event,
    Emitter<ProfileState> emit,
  ) async {
    emit(
      state.copyWith(
        status: ProfileStatus.loading,
        clearError: true,
        clearDestination: true,
      ),
    );
    try {
      final profile = await _getProfile(forceRefresh: event.forceRefresh);
      emit(ProfileState.fromDomain(profile));
    } on Object {
      emit(
        state.copyWith(
          status: ProfileStatus.error,
          errorMessage: profileLoadError,
        ),
      );
    }
  }

  Future<void> _onSignOutPressed(
    ProfileSignOutPressed event,
    Emitter<ProfileState> emit,
  ) async {
    if (state.isSigningOut) return;
    emit(state.copyWith(isSigningOut: true, clearError: true));
    try {
      await _signOut();
      await _analytics.setUserId(null);
      emit(
        state.copyWith(
          isSigningOut: false,
          destination: ProfileDestination.login,
        ),
      );
    } on Object catch (error) {
      emit(
        state.copyWith(
          isSigningOut: false,
          errorMessage: authFailureMessage(error),
        ),
      );
    }
  }

  void _onSettingsPressed(
    ProfileSettingsPressed event,
    Emitter<ProfileState> emit,
  ) {
    // Settings only holds Personal info plus the curiosity notification
    // toggle, so without the flag the hub would be a one-cell detour.
    emit(
      state.copyWith(
        destination: _remoteConfig.dailyCuriosityEnabled
            ? ProfileDestination.settings
            : ProfileDestination.personalInfo,
      ),
    );
  }

  void _onNavigationHandled(
    ProfileNavigationHandled event,
    Emitter<ProfileState> emit,
  ) {
    emit(state.copyWith(clearDestination: true));
  }
}
