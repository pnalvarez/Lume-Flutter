import 'package:flutter/foundation.dart';
import 'package:lume/layers/domain/models/push/notification_permission.dart';

@immutable
final class NotificationsState {
  const NotificationsState({
    this.teaser = DailyTeaserStatus.unsupported,
    this.pendingEnabled,
    this.errorMessage,
  });

  /// Daily curiosity notification toggle. `unsupported` (the default, also
  /// while it loads or when Remote Config turns the feature off) hides the cell.
  final DailyTeaserStatus teaser;

  /// Optimistic switch position: what the user just chose while the backend
  /// call is in flight. Null once it settles, so the switch falls back to
  /// [teaser] (the last confirmed state), which is the rollback on error.
  final bool? pendingEnabled;
  final String? errorMessage;

  bool get isUpdating => pendingEnabled != null;
  bool get showCuriosityCell => teaser != DailyTeaserStatus.unsupported;
  bool get blockedBySystem => teaser == DailyTeaserStatus.blockedBySystem;
  bool get curiosityOn => pendingEnabled ?? teaser == DailyTeaserStatus.enabled;

  /// The switch can be flipped: not blocked by the OS. It stays enabled while
  /// an update is in flight so the press always responds.
  bool get canToggle => showCuriosityCell && !blockedBySystem;

  NotificationsState copyWith({
    DailyTeaserStatus? teaser,
    bool? pendingEnabled,
    bool clearPending = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return NotificationsState(
      teaser: teaser ?? this.teaser,
      pendingEnabled: clearPending
          ? null
          : pendingEnabled ?? this.pendingEnabled,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is NotificationsState &&
      other.teaser == teaser &&
      other.pendingEnabled == pendingEnabled &&
      other.errorMessage == errorMessage;

  @override
  int get hashCode => Object.hash(teaser, pendingEnabled, errorMessage);
}
