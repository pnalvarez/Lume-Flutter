import 'package:flutter/foundation.dart';

enum SettingsDestination { personalInfo, notifications }

@immutable
final class SettingsState {
  const SettingsState({this.destination, this.showNotifications = true});

  final SettingsDestination? destination;

  /// False when the only notification setting (daily curiosity) is switched
  /// off by Remote Config, so the cell would lead to an empty screen.
  final bool showNotifications;

  SettingsState copyWith({
    SettingsDestination? destination,
    bool clearDestination = false,
  }) {
    return SettingsState(
      destination: clearDestination ? null : destination ?? this.destination,
      showNotifications: showNotifications,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SettingsState &&
      other.destination == destination &&
      other.showNotifications == showNotifications;

  @override
  int get hashCode => Object.hash(destination, showNotifications);
}
