import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume_design_system/molecules/badges/reward_badge.dart';
import 'package:lume_design_system/molecules/bubbles/speech_bubble.dart';
import 'package:lume_design_system/molecules/chips/stat_chip.dart';
import 'package:lume_design_system/molecules/tiles/checklist_row.dart';
import 'package:lume_design_system/theme/lume_theme.dart';

Widget _wrap(Widget child) => MaterialApp(
  theme: lumeLightTheme(),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  group('StatChip cap', () {
    testWidgets('shows value only without cap', (tester) async {
      const chip = StatChip(icon: Icons.bolt, label: 'E', value: '5');
      await tester.pumpWidget(_wrap(chip));
      expect(find.text('5'), findsOneWidget);
      expect(find.text('/ 10'), findsNothing);
    });

    testWidgets('shows value and cap', (tester) async {
      const chip = StatChip(
        icon: Icons.bolt,
        label: 'E',
        value: '5',
        cap: '10',
      );
      await tester.pumpWidget(_wrap(chip));
      expect(find.text('5'), findsOneWidget);
      expect(find.text('/ 10'), findsOneWidget);
    });
  });

  group('RewardBadge', () {
    testWidgets('energy uses the bolt icon', (tester) async {
      const badge = RewardBadge(kind: RewardKind.energy, amount: '+5');
      await tester.pumpWidget(_wrap(badge));
      expect(find.text('+5'), findsOneWidget);
      expect(find.byIcon(Icons.bolt_rounded), findsOneWidget);
    });

    testWidgets('coins uses the coin icon', (tester) async {
      const badge = RewardBadge(kind: RewardKind.coins, amount: '+25');
      await tester.pumpWidget(_wrap(badge));
      expect(find.text('+25'), findsOneWidget);
      expect(find.byIcon(Icons.monetization_on_rounded), findsOneWidget);
    });
  });

  group('SpeechBubble', () {
    testWidgets('renders avatar and message', (tester) async {
      const bubble = SpeechBubble(avatar: Icon(Icons.star), message: 'Oi');
      await tester.pumpWidget(_wrap(bubble));
      expect(find.byIcon(Icons.star), findsOneWidget);
      expect(find.text('Oi'), findsOneWidget);
    });
  });

  group('ChecklistRow', () {
    testWidgets('pending shows empty circle and fires onTap', (tester) async {
      var taps = 0;
      final row = ChecklistRow(title: 'Task', done: false, onTap: () => taps++);
      await tester.pumpWidget(_wrap(row));
      expect(find.byIcon(Icons.radio_button_unchecked_rounded), findsOneWidget);
      await tester.tap(find.text('Task'));
      expect(taps, 1);
    });

    testWidgets('done shows check and strikes the title', (tester) async {
      const row = ChecklistRow(title: 'Task', done: true);
      await tester.pumpWidget(_wrap(row));
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      final text = tester.widget<Text>(find.text('Task'));
      expect(text.style?.decoration, TextDecoration.lineThrough);
    });

    testWidgets('renders trailing reward', (tester) async {
      const row = ChecklistRow(
        title: 'Task',
        done: false,
        trailing: RewardBadge(kind: RewardKind.coins, amount: '+3'),
      );
      await tester.pumpWidget(_wrap(row));
      expect(find.text('+3'), findsOneWidget);
    });

    testWidgets('meets the minimum touch height', (tester) async {
      const row = ChecklistRow(title: 'Task', done: false);
      await tester.pumpWidget(_wrap(row));
      final size = tester.getSize(find.byType(ChecklistRow));
      expect(size.height, greaterThanOrEqualTo(48));
    });
  });
}
