import 'package:flutter/foundation.dart';

@immutable
sealed class MergeEvent {
  const MergeEvent();
}

final class MergeStarted extends MergeEvent {
  const MergeStarted();
}
