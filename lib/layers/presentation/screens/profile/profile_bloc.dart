import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:lume/common/strings/curiosity_strings.dart';
import 'package:lume/common/strings/profile_strings.dart';
import 'package:lume/core/analytics/analytics.dart';
import 'package:lume/core/analytics/curiosity_analytics.dart';
import 'package:lume/core/remote_config/remote_config.dart';
import 'package:lume/layers/domain/models/push/notification_permission.dart';
import 'package:lume/layers/domain/usecases/get_daily_teaser_status.dart';
import 'package:lume/layers/domain/usecases/get_profile.dart';
import 'package:lume/layers/domain/usecases/open_notification_settings.dart';
import 'package:lume/layers/domain/usecases/set_daily_teaser_enabled.dart';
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
    this._getDailyTeaserStatus,
    this._setDailyTeaserEnabled,
    this._openNotificationSettings,
    this._curiosityAnalytics,
    this._remoteConfig,
  ) : super(const ProfileState()) {
    on<ProfileStarted>(_onStarted);
    on<ProfileSignOutPressed>(_onSignOutPressed);
    on<ProfilePersonalInfoPressed>(_onPersonalInfoPressed);
    on<ProfileNavigationHandled>(_onNavigationHandled);
    on<ProfileTeaserToggled>(_onTeaserToggled);
    on<ProfileTeaserSettingsPressed>(_onTeaserSettingsPressed);
    on<ProfileTeaserRefreshed>(_onTeaserRefreshed);
  }

  final IGetProfile _getProfile;
  final ISignOut _signOut;
  final IAnalytics _analytics;
  final IGetDailyTeaserStatus _getDailyTeaserStatus;
  final ISetDailyTeaserEnabled _setDailyTeaserEnabled;
  final IOpenNotificationSettings _openNotificationSettings;
  final ICuriosityAnalytics _curiosityAnalytics;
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
      emit(ProfileState.fromDomain(profile).copyWith(teaser: state.teaser));
      await _refreshTeaser(emit);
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

  /// Best effort: if it cannot be read the card stays as it was.
  Future<void> _refreshTeaser(Emitter<ProfileState> emit) async {
    if (!_remoteConfig.dailyCuriosityEnabled) {
      // Feature off: hide the cell and skip the notification status lookup.
      emit(state.copyWith(teaser: DailyTeaserStatus.unsupported));
      return;
    }
    try {
      emit(state.copyWith(teaser: await _getDailyTeaserStatus()));
    } on Object {
      // Keep the previous toggle state.
    }
  }

  Future<void> _onTeaserRefreshed(
    ProfileTeaserRefreshed event,
    Emitter<ProfileState> emit,
  ) async {
    if (state.isUpdatingTeaser) return;
    await _refreshTeaser(emit);
  }

  Future<void> _onTeaserToggled(
    ProfileTeaserToggled event,
    Emitter<ProfileState> emit,
  ) async {
    if (!state.canToggleTeaser) return;
    emit(state.copyWith(isUpdatingTeaser: true, clearError: true));
    try {
      final result = await _setDailyTeaserEnabled(enabled: event.enabled);
      emit(state.copyWith(teaser: result, isUpdatingTeaser: false));
      if ((result == DailyTeaserStatus.enabled) == event.enabled &&
          result != DailyTeaserStatus.unsupported) {
        _curiosityAnalytics.pushSettingChanged(enabled: event.enabled);
      }
    } on Object {
      emit(
        state.copyWith(
          isUpdatingTeaser: false,
          errorMessage: curiosityTeaserUpdateError,
        ),
      );
      await _refreshTeaser(emit);
    }
  }

  Future<void> _onTeaserSettingsPressed(
    ProfileTeaserSettingsPressed event,
    Emitter<ProfileState> emit,
  ) async {
    await _openNotificationSettings();
  }

  void _onPersonalInfoPressed(
    ProfilePersonalInfoPressed event,
    Emitter<ProfileState> emit,
  ) {
    emit(state.copyWith(destination: ProfileDestination.personalInfo));
  }

  void _onNavigationHandled(
    ProfileNavigationHandled event,
    Emitter<ProfileState> emit,
  ) {
    emit(state.copyWith(clearDestination: true));
  }
}
