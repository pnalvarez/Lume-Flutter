import 'package:flutter/foundation.dart';

@immutable
sealed class ProfileEvent {
  const ProfileEvent();
}

final class ProfileStarted extends ProfileEvent {
  const ProfileStarted({this.forceRefresh = false});

  final bool forceRefresh;
}

final class ProfileSignOutPressed extends ProfileEvent {
  const ProfileSignOutPressed();
}

final class ProfilePersonalInfoPressed extends ProfileEvent {
  const ProfilePersonalInfoPressed();
}

final class ProfileNavigationHandled extends ProfileEvent {
  const ProfileNavigationHandled();
}

/// The daily teaser switch was flipped to [enabled].
final class ProfileTeaserToggled extends ProfileEvent {
  const ProfileTeaserToggled({required this.enabled});

  final bool enabled;
}

/// "Abrir ajustes": send the user to the OS notification settings.
final class ProfileTeaserSettingsPressed extends ProfileEvent {
  const ProfileTeaserSettingsPressed();
}

/// Re-reads the teaser state (e.g. after coming back from the OS settings).
final class ProfileTeaserRefreshed extends ProfileEvent {
  const ProfileTeaserRefreshed();
}
