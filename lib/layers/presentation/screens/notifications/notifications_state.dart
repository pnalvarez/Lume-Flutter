import 'package:flutter/foundation.dart';
import 'package:lume/layers/domain/models/push/notification_permission.dart';

@immutable
final class NotificationsState {
  const NotificationsState({
    this.teaser = DailyTeaserStatus.unsupported,
    this.isUpdating = false,
    this.errorMessage,
  });

  /// Daily curiosity notification toggle. `unsupported` (the default, also
  /// while it loads or when Remote Config turns the feature off) hides the cell.
  final DailyTeaserStatus teaser;
  final bool isUpdating;
  final String? errorMessage;

  bool get showCuriosityCell => teaser != DailyTeaserStatus.unsupported;
  bool get blockedBySystem => teaser == DailyTeaserStatus.blockedBySystem;
  bool get curiosityOn => teaser == DailyTeaserStatus.enabled;

  /// The switch can be flipped: not blocked by the OS and not mid-update.
  bool get canToggle => showCuriosityCell && !blockedBySystem && !isUpdating;

  NotificationsState copyWith({
    DailyTeaserStatus? teaser,
    bool? isUpdating,
    String? errorMessage,
    bool clearError = false,
  }) {
    return NotificationsState(
      teaser: teaser ?? this.teaser,
      isUpdating: isUpdating ?? this.isUpdating,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is NotificationsState &&
      other.teaser == teaser &&
      other.isUpdating == isUpdating &&
      other.errorMessage == errorMessage;

  @override
  int get hashCode => Object.hash(teaser, isUpdating, errorMessage);
}
