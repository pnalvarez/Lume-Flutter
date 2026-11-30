import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:lume/common/strings/curiosity_strings.dart';
import 'package:lume/core/analytics/curiosity_analytics.dart';
import 'package:lume/core/remote_config/remote_config.dart';
import 'package:lume/layers/domain/models/push/notification_permission.dart';
import 'package:lume/layers/domain/usecases/get_daily_teaser_status.dart';
import 'package:lume/layers/domain/usecases/open_notification_settings.dart';
import 'package:lume/layers/domain/usecases/set_daily_teaser_enabled.dart';
import 'package:lume/layers/presentation/screens/notifications/notifications_event.dart';
import 'package:lume/layers/presentation/screens/notifications/notifications_state.dart';

@injectable
final class NotificationsBloc
    extends Bloc<NotificationsEvent, NotificationsState> {
  NotificationsBloc(
    this._getDailyTeaserStatus,
    this._setDailyTeaserEnabled,
    this._openNotificationSettings,
    this._curiosityAnalytics,
    this._remoteConfig,
  ) : super(const NotificationsState()) {
    on<NotificationsStarted>(_onStarted);
    on<NotificationsRefreshed>(_onRefreshed);
    on<NotificationsCuriosityToggled>(_onToggled);
    on<NotificationsOpenSettingsPressed>(_onOpenSettingsPressed);
  }

  final IGetDailyTeaserStatus _getDailyTeaserStatus;
  final ISetDailyTeaserEnabled _setDailyTeaserEnabled;
  final IOpenNotificationSettings _openNotificationSettings;
  final ICuriosityAnalytics _curiosityAnalytics;
  final IRemoteConfig _remoteConfig;

  Future<void> _onStarted(
    NotificationsStarted event,
    Emitter<NotificationsState> emit,
  ) => _refresh(emit);

  Future<void> _onRefreshed(
    NotificationsRefreshed event,
    Emitter<NotificationsState> emit,
  ) async {
    if (state.isUpdating) return;
    await _refresh(emit);
  }

  /// Best effort: if it cannot be read the cell stays as it was.
  Future<void> _refresh(Emitter<NotificationsState> emit) async {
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

  Future<void> _onToggled(
    NotificationsCuriosityToggled event,
    Emitter<NotificationsState> emit,
  ) async {
    if (!state.canToggle) return;
    emit(state.copyWith(isUpdating: true, clearError: true));
    try {
      final result = await _setDailyTeaserEnabled(enabled: event.enabled);
      emit(state.copyWith(teaser: result, isUpdating: false));
      if ((result == DailyTeaserStatus.enabled) == event.enabled &&
          result != DailyTeaserStatus.unsupported) {
        _curiosityAnalytics.pushSettingChanged(enabled: event.enabled);
      }
    } on Object {
      emit(
        state.copyWith(
          isUpdating: false,
          errorMessage: curiosityTeaserUpdateError,
        ),
      );
      await _refresh(emit);
    }
  }

  Future<void> _onOpenSettingsPressed(
    NotificationsOpenSettingsPressed event,
    Emitter<NotificationsState> emit,
  ) async {
    await _openNotificationSettings();
  }
}
