import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:lume/core/remote_config/remote_config.dart';
import 'package:lume/layers/presentation/screens/settings/settings_event.dart';
import 'package:lume/layers/presentation/screens/settings/settings_state.dart';

@injectable
final class SettingsBloc extends Bloc<SettingsEvent, SettingsState> {
  SettingsBloc(IRemoteConfig remoteConfig)
    : super(
        SettingsState(showNotifications: remoteConfig.dailyCuriosityEnabled),
      ) {
    on<SettingsPersonalInfoPressed>(_onPersonalInfoPressed);
    on<SettingsNotificationsPressed>(_onNotificationsPressed);
    on<SettingsNavigationHandled>(_onNavigationHandled);
  }

  void _onPersonalInfoPressed(
    SettingsPersonalInfoPressed event,
    Emitter<SettingsState> emit,
  ) {
    emit(state.copyWith(destination: SettingsDestination.personalInfo));
  }

  void _onNotificationsPressed(
    SettingsNotificationsPressed event,
    Emitter<SettingsState> emit,
  ) {
    emit(state.copyWith(destination: SettingsDestination.notifications));
  }

  void _onNavigationHandled(
    SettingsNavigationHandled event,
    Emitter<SettingsState> emit,
  ) {
    emit(state.copyWith(clearDestination: true));
  }
}
