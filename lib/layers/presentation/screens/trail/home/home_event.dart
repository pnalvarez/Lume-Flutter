import 'package:flutter/foundation.dart';

@immutable
sealed class HomeEvent {
  const HomeEvent();
}

final class HomeStarted extends HomeEvent {
  const HomeStarted({this.forceRefresh = false});

  final bool forceRefresh;
}

final class HomeTrailPressed extends HomeEvent {
  const HomeTrailPressed(this.trailId);

  final int trailId;
}

final class HomeNavigationHandled extends HomeEvent {
  const HomeNavigationHandled();
}

/// The curiosity dialog was closed (button, barrier or back).
final class HomeCuriosityDialogHandled extends HomeEvent {
  const HomeCuriosityDialogHandled();
}

/// The user asked to (re)open today's curiosity.
final class HomeCuriosityPressed extends HomeEvent {
  const HomeCuriosityPressed();
}

/// The pre-permission dialog was answered: [allow] is "Permitir" (true) or
/// "Agora não" (false).
final class HomePushPromptAnswered extends HomeEvent {
  const HomePushPromptAnswered({required this.allow});

  final bool allow;
}

/// The notification pre-permission dialog is on screen (analytics only).
final class HomePushPromptShown extends HomeEvent {
  const HomePushPromptShown();
}

/// The curiosity dialog is on screen (analytics only).
final class HomeCuriosityDialogShown extends HomeEvent {
  const HomeCuriosityDialogShown();
}
