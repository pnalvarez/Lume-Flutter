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
  var _latestToggleId = 0;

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

  /// Optimistic: the switch moves right away and rolls back if the update
  /// fails. Each press gets an id so a slow, older response cannot overwrite
  /// the outcome of a newer press.
  Future<void> _onToggled(
    NotificationsCuriosityToggled event,
    Emitter<NotificationsState> emit,
  ) async {
    if (!state.canToggle) return;
    final requestId = ++_latestToggleId;
    emit(state.copyWith(pendingEnabled: event.enabled, clearError: true));
    try {
      final result = await _setDailyTeaserEnabled(enabled: event.enabled);
      if (requestId != _latestToggleId) return;
      emit(state.copyWith(teaser: result, clearPending: true));
      if ((result == DailyTeaserStatus.enabled) == event.enabled &&
          result != DailyTeaserStatus.unsupported) {
        _curiosityAnalytics.pushSettingChanged(enabled: event.enabled);
      }
    } on Object {
      if (requestId != _latestToggleId) return;
      // Dropping the optimistic value reverts the switch to the last
      // confirmed state.
      emit(
        state.copyWith(
          clearPending: true,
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
