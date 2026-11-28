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

/// Home row model for today's curiosity: title plus a short excerpt.
@immutable
final class HomeCuriosityUi {
  const HomeCuriosityUi({
    required this.id,
    required this.title,
    required this.description,
  });

  /// Max characters of the paragraph shown as the row caption.
  static const int excerptMaxLength = 120;

  final String id;
  final String title;
  final String description;

  factory HomeCuriosityUi.fromDomain(CuriosityDomain curiosity) {
    final teaser = curiosity.teaser.trim();
    final source = teaser.isNotEmpty ? teaser : curiosity.content.trim();
    return HomeCuriosityUi(
      id: curiosity.id,
      title: curiosity.title.trim(),
      description: excerpt(source),
    );
  }

  /// Collapses whitespace and ellipsizes at [excerptMaxLength].
  static String excerpt(String text) {
    final collapsed = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (collapsed.length <= excerptMaxLength) return collapsed;
    return '${collapsed.substring(0, excerptMaxLength).trimRight()}…';
  }

  @override
  bool operator ==(Object other) =>
      other is HomeCuriosityUi &&
      other.id == id &&
      other.title == title &&
      other.description == description;

  @override
  int get hashCode => Object.hash(id, title, description);
}

@immutable
final class HomeState {
  const HomeState({
    this.status = HomeStatus.loading,
    this.greetingName = '',
    this.trails = const [],
    this.curiosity,
    this.errorMessage,
    this.selectedTrailId,
  });

  final HomeStatus status;
  final String greetingName;
  final List<HomeTrailCardUi> trails;

  /// Today's curiosity; null when none exists or it failed to load.
  final HomeCuriosityUi? curiosity;
  final String? errorMessage;
  final int? selectedTrailId;

  HomeState copyWith({
    HomeStatus? status,
    String? greetingName,
    List<HomeTrailCardUi>? trails,
    HomeCuriosityUi? curiosity,
    String? errorMessage,
    int? selectedTrailId,
    bool clearCuriosity = false,
    bool clearError = false,
    bool clearSelectedTrail = false,
  }) {
    return HomeState(
      status: status ?? this.status,
      greetingName: greetingName ?? this.greetingName,
      trails: trails ?? this.trails,
      curiosity: clearCuriosity ? null : curiosity ?? this.curiosity,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      selectedTrailId: clearSelectedTrail
          ? null
          : selectedTrailId ?? this.selectedTrailId,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is HomeState &&
      other.status == status &&
      other.greetingName == greetingName &&
      listEquals(other.trails, trails) &&
      other.curiosity == curiosity &&
      other.errorMessage == errorMessage &&
      other.selectedTrailId == selectedTrailId;

  @override
  int get hashCode => Object.hash(
    status,
    greetingName,
    Object.hashAll(trails),
    curiosity,
    errorMessage,
    selectedTrailId,
  );
}
