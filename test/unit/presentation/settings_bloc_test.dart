import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/layers/presentation/screens/settings/settings_bloc.dart';
import 'package:lume/layers/presentation/screens/settings/settings_event.dart';
import 'package:lume/layers/presentation/screens/settings/settings_state.dart';
import '../../helpers/fake_remote_config.dart';

void main() {
  blocTest<SettingsBloc, SettingsState>(
    'personal info press sets destination',
    build: () => SettingsBloc(FakeRemoteConfig()),
    act: (bloc) => bloc.add(const SettingsPersonalInfoPressed()),
    expect: () => [
      isA<SettingsState>().having(
        (s) => s.destination,
        'destination',
        SettingsDestination.personalInfo,
      ),
    ],
  );

  blocTest<SettingsBloc, SettingsState>(
    'notifications press sets destination',
    build: () => SettingsBloc(FakeRemoteConfig()),
    act: (bloc) => bloc.add(const SettingsNotificationsPressed()),
    expect: () => [
      isA<SettingsState>().having(
        (s) => s.destination,
        'destination',
        SettingsDestination.notifications,
      ),
    ],
  );

  blocTest<SettingsBloc, SettingsState>(
    'navigation handled clears destination',
    build: () => SettingsBloc(FakeRemoteConfig()),
    seed: () =>
        const SettingsState(destination: SettingsDestination.personalInfo),
    act: (bloc) => bloc.add(const SettingsNavigationHandled()),
    expect: () => [
      isA<SettingsState>().having((s) => s.destination, 'destination', isNull),
    ],
  );

  test('shows the notifications cell when daily curiosity is on', () {
    final bloc = SettingsBloc(FakeRemoteConfig());
    expect(bloc.state.showNotifications, isTrue);
    bloc.close();
  });

  test('hides the notifications cell when daily curiosity is off', () async {
    final bloc = SettingsBloc(FakeRemoteConfig(dailyCuriosity: false));
    expect(bloc.state.showNotifications, isFalse);
    bloc.add(const SettingsPersonalInfoPressed());
    await bloc.stream.first;
    expect(bloc.state.showNotifications, isFalse);
    await bloc.close();
  });
}
