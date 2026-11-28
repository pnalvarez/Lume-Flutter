import 'dart:async';

import 'package:flutter/foundation.dart';

/// Tracks app-level modal overlays (e.g. the level-up dialog) so lower
/// priority dialogs can wait instead of stacking on top of them.
///
/// Hosts call [enter] / [exit] around the modal they present; features that
/// want to show a dialog await [waitUntilIdle] first.
final class BlockingOverlayGate {
  BlockingOverlayGate._();

  static final ValueNotifier<int> _active = ValueNotifier<int>(0);

  static bool get isIdle => _active.value == 0;

  static void enter() => _active.value += 1;

  static void exit() {
    if (_active.value > 0) _active.value -= 1;
  }

  /// Completes once no blocking overlay is visible.
  static Future<void> waitUntilIdle() async {
    while (!isIdle) {
      final completer = Completer<void>();
      void onChange() {
        if (isIdle && !completer.isCompleted) completer.complete();
      }

      _active.addListener(onChange);
      try {
        await completer.future;
      } finally {
        _active.removeListener(onChange);
      }
    }
  }

  @visibleForTesting
  static void reset() => _active.value = 0;
}
