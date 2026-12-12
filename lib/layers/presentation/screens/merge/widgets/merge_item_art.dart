import 'package:flutter/material.dart';

/// Looks up the art of a Merge item from its data.
///
/// The tile asks for art by chain and level and never draws it itself, so real
/// art can replace the placeholder by passing another source, without touching
/// the tile.
abstract interface class MergeItemArtSource {
  /// The art of the item, drawn inside a square of [size] logical pixels.
  Widget build(
    BuildContext context, {
    required String chain,
    required int level,
    required double size,
  });
}

/// Placeholder art: one emoji per catalog item (4 chains x 8 levels).
class MergeEmojiArtSource implements MergeItemArtSource {
  const MergeEmojiArtSource();

  /// Shown for a chain or level the catalog does not define.
  static const String fallback = '❔';

  /// Share of the square that the emoji fills.
  static const double _fill = 0.55;

  /// The emoji of an item, or [fallback].
  static String emojiFor(String chain, int level) {
    return _emoji['$chain:$level'] ?? fallback;
  }

  @override
  Widget build(
    BuildContext context, {
    required String chain,
    required int level,
    required double size,
  }) {
    return Text(
      emojiFor(chain, level),
      textScaler: TextScaler.noScaling,
      style: TextStyle(fontSize: size * _fill, height: 1),
    );
  }

  static const Map<String, String> _emoji = {
    'renaissance:1': '✏️',
    'renaissance:2': '📝',
    'renaissance:3': '🔵',
    'renaissance:4': '🖌️',
    'renaissance:5': '🎨',
    'renaissance:6': '📐',
    'renaissance:7': '⛪',
    'renaissance:8': '🖼️',
    'impressionism:1': '🧴',
    'impressionism:2': '🌳',
    'impressionism:3': '🖍️',
    'impressionism:4': '🌈',
    'impressionism:5': '🌅',
    'impressionism:6': '🍷',
    'impressionism:7': '🩰',
    'impressionism:8': '🪷',
    'europe:1': '🪨',
    'europe:2': '🏛️',
    'europe:3': '🏟️',
    'europe:4': '🕌',
    'europe:5': '🏰',
    'europe:6': '👑',
    'europe:7': '🗼',
    'europe:8': '🧱',
    'americas:1': '🏜️',
    'americas:2': '🔺',
    'americas:3': '🦙',
    'americas:4': '🦅',
    'americas:5': '⛵',
    'americas:6': '🏚️',
    'americas:7': '📜',
    'americas:8': '🗽',
  };
}
