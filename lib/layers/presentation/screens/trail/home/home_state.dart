import 'package:flutter/foundation.dart';
import 'package:lume/layers/domain/helpers/trail_progress_calculator.dart';
import 'package:lume/layers/domain/models/curiosity/curiosity_domain.dart';
import 'package:lume/layers/domain/models/game/game_trail_domain.dart';

enum HomeStatus { loading, ready, error }

@immutable
final class HomeTrailCardUi {
  const HomeTrailCardUi({
    required this.trailId,
    required this.title,
    required this.emoji,
    required this.completedSubmodules,
    required this.totalSubmodules,
    required this.progressPercent,
  });

  final int trailId;
  final String title;
  final String emoji;
  final int completedSubmodules;
  final int totalSubmodules;
  final int progressPercent;

  factory HomeTrailCardUi.fromDomain({
    required GameTrailDomain trail,
    required Map<int, int> pairScores,
    required ITrailProgressCalculator progressCalculator,
  }) {
    final total = progressCalculator.totalSubmoduleCount(trail);
    final done = progressCalculator.completedSubmoduleCount(
      trail: trail,
      pairScores: pairScores,
    );
    return HomeTrailCardUi(
      trailId: trail.id,
      title: trail.title,
      emoji: (trail.emoji?.trim().isNotEmpty ?? false)
          ? trail.emoji!.trim()
          : '🎮',
      completedSubmodules: done,
      totalSubmodules: total,
      progressPercent: progressCalculator.progressPercent(
        trail: trail,
        pairScores: pairScores,
      ),
    );
  }
}

/// Home row model for today's curiosity: only its title, shown as the row
/// description. The teaser and full paragraph live in the curiosity dialog.
@immutable
final class HomeCuriosityUi {
  const HomeCuriosityUi({required this.id, required this.title});

  final String id;
  final String title;

  /// Null when the curiosity has no title: the row has nothing to show.
  static HomeCuriosityUi? fromDomain(CuriosityDomain curiosity) {
    final title = curiosity.title.trim();
    if (title.isEmpty) return null;
    return HomeCuriosityUi(id: curiosity.id, title: title);
  }

  @override
  bool operator ==(Object other) =>
      other is HomeCuriosityUi && other.id == id && other.title == title;

  @override
  int get hashCode => Object.hash(id, title);
}

@immutable
final class HomeState {
  const HomeState({
    this.status = HomeStatus.loading,
    this.greetingName = '',
    this.trails = const [],
    this.errorMessage,
    this.selectedTrailId,
    this.curiosity,
    this.pendingCuriosityDialog = false,
    this.pendingPushPrompt = false,
    this.isHandlingPushPrompt = false,
    this.showMerge = false,
  });

  final HomeStatus status;
  final String greetingName;
  final List<HomeTrailCardUi> trails;

  final String? errorMessage;
  final int? selectedTrailId;

  /// Today's curiosity, when one is available (null if none or it failed).
  final CuriosityDomain? curiosity;

  /// The Home row for today's curiosity; null hides the row.
  HomeCuriosityUi? get curiosityRow {
    final c = curiosity;
    return c == null ? null : HomeCuriosityUi.fromDomain(c);
  }

  /// True when the bloc wants the Home page to present the curiosity dialog.
  /// The page clears it via `HomeCuriosityDialogHandled`.
  final bool pendingCuriosityDialog;

  /// True on the first Home open, until the notification pre-permission
  /// dialog is answered. Cleared by the bloc once the answer is processed.
  final bool pendingPushPrompt;

  /// The answer is being processed (OS prompt, registration): the dialog is
  /// gone but the queue is still held.
  final bool isHandlingPushPrompt;

  /// Whether Lume Merge is on (Remote Config `lume_merge_enabled`).
  final bool showMerge;

  /// Whether Home shows the Merge hero card. Only once Home is ready, so the
  /// card never shows over the loading or error states.
  bool get showMergeCard => showMerge && status == HomeStatus.ready;

  /// Whether the page may present the notification dialog right now.
  bool get shouldShowPushPrompt =>
      pendingPushPrompt && !isHandlingPushPrompt && status == HomeStatus.ready;

  /// Whether the page may present the curiosity dialog right now. It queues
  /// behind the notification dialog so the two never overlap.
  bool get shouldShowCuriosityDialog =>
      pendingCuriosityDialog &&
      !pendingPushPrompt &&
      curiosity != null &&
      status == HomeStatus.ready;

  HomeState copyWith({
    HomeStatus? status,
    String? greetingName,
    List<HomeTrailCardUi>? trails,
    String? errorMessage,
    int? selectedTrailId,
    bool clearError = false,
    bool clearSelectedTrail = false,
    bool clearCuriosity = false,
    CuriosityDomain? curiosity,
    bool? pendingCuriosityDialog,
    bool? pendingPushPrompt,
    bool? isHandlingPushPrompt,
    bool? showMerge,
  }) {
    return HomeState(
      status: status ?? this.status,
      greetingName: greetingName ?? this.greetingName,
      trails: trails ?? this.trails,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      selectedTrailId: clearSelectedTrail
          ? null
          : selectedTrailId ?? this.selectedTrailId,
      curiosity: clearCuriosity ? null : curiosity ?? this.curiosity,
      pendingCuriosityDialog: clearCuriosity
          ? false
          : pendingCuriosityDialog ?? this.pendingCuriosityDialog,
      pendingPushPrompt: pendingPushPrompt ?? this.pendingPushPrompt,
      isHandlingPushPrompt: isHandlingPushPrompt ?? this.isHandlingPushPrompt,
      showMerge: showMerge ?? this.showMerge,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is HomeState &&
      other.status == status &&
      other.greetingName == greetingName &&
      listEquals(other.trails, trails) &&
      other.errorMessage == errorMessage &&
      other.selectedTrailId == selectedTrailId &&
      other.curiosity == curiosity &&
      other.pendingCuriosityDialog == pendingCuriosityDialog &&
      other.pendingPushPrompt == pendingPushPrompt &&
      other.isHandlingPushPrompt == isHandlingPushPrompt &&
      other.showMerge == showMerge;

  @override
  int get hashCode => Object.hash(
    status,
    greetingName,
    Object.hashAll(trails),
    errorMessage,
    selectedTrailId,
    curiosity,
    pendingCuriosityDialog,
    pendingPushPrompt,
    isHandlingPushPrompt,
    showMerge,
  );
}
